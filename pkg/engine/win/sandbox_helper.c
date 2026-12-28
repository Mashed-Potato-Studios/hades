// Runs one shell command inside a Windows AppContainer with only the folders it is given.
// Hades starts this program instead of Git Bash; it prepares the AppContainer's access,
// starts Git Bash inside the container under a Job Object, and passes its exit code back.
#define _WIN32_WINNT 0x0A00
#define _CRT_SECURE_NO_WARNINGS
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <userenv.h>
#include <sddl.h>
#include <aclapi.h>
#include <shellapi.h>
#include <stdio.h>
#include <stdarg.h>
#include <stdlib.h>
#include <wchar.h>
#include <wctype.h>

#define PROFILE_BASE L"Hades.Agent"
#define PROFILE_LOCAL L"Hades.Agent.Local"

// Read and execute: enough to run programs and read files, but not change them.
#define ACCESS_READ (FILE_GENERIC_READ | FILE_GENERIC_EXECUTE)
// Create, change and remove files and folders, but not rewrite their permissions.
#define ACCESS_WRITE (FILE_GENERIC_READ | FILE_GENERIC_WRITE | FILE_GENERIC_EXECUTE | DELETE | FILE_DELETE_CHILD)
#define WRITE_BITS (FILE_WRITE_DATA | FILE_APPEND_DATA | FILE_WRITE_EA | FILE_WRITE_ATTRIBUTES | DELETE | FILE_DELETE_CHILD | WRITE_DAC | WRITE_OWNER)

static void say_wide(const wchar_t *text) {
    int n = WideCharToMultiByte(CP_UTF8, 0, text, -1, NULL, 0, NULL, NULL);
    if (n <= 1) return;
    char *buf = (char *)malloc((size_t)n);
    if (!buf) return;
    WideCharToMultiByte(CP_UTF8, 0, text, -1, buf, n, NULL, NULL);
    DWORD wrote = 0;
    HANDLE h = GetStdHandle(STD_ERROR_HANDLE);
    if (h != INVALID_HANDLE_VALUE && h != NULL) {
        WriteFile(h, buf, (DWORD)(n - 1), &wrote, NULL);
    }
    free(buf);
}

static void failf(const wchar_t *fmt, ...) {
    wchar_t buf[4096];
    va_list ap;
    va_start(ap, fmt);
    _vsnwprintf_s(buf, 4096, _TRUNCATE, fmt, ap);
    va_end(ap);
    say_wide(buf);
    say_wide(L"\n");
    ExitProcess(125);
}

static BOOL sid_matches_ace(PACE_HEADER ace, PSID sid) {
    if (!ace) return FALSE;
    if (ace->AceType == ACCESS_ALLOWED_ACE_TYPE || ace->AceType == ACCESS_DENIED_ACE_TYPE) {
        PSID got = (PSID)&((PACCESS_ALLOWED_ACE)ace)->SidStart;
        return EqualSid(sid, got);
    }
    return FALSE;
}

static BOOL dacl_has_write_for(PACL dacl, PSID sid) {
    if (!dacl) return FALSE;
    for (DWORD i = 0; i < dacl->AceCount; i++) {
        PVOID raw = NULL;
        if (!GetAce(dacl, i, &raw)) continue;
        PACE_HEADER ace = (PACE_HEADER)raw;
        if (ace->AceType == ACCESS_ALLOWED_ACE_TYPE && sid_matches_ace(ace, sid)) {
            PACCESS_ALLOWED_ACE allowed = (PACCESS_ALLOWED_ACE)ace;
            if ((allowed->Mask & WRITE_BITS) != 0) return TRUE;
        }
    }
    return FALSE;
}

// Whether the DACL gives `sid` at least `mask`, with inheritance on a folder when needed, and no write when told.
static BOOL dacl_has_access(PACL dacl, PSID sid, DWORD mask, BOOL folder, BOOL no_write) {
    if (!dacl) return FALSE;
    if (no_write && dacl_has_write_for(dacl, sid)) return FALSE;
    BOOL found = FALSE;
    for (DWORD i = 0; i < dacl->AceCount; i++) {
        PVOID raw = NULL;
        if (!GetAce(dacl, i, &raw)) continue;
        PACE_HEADER ace = (PACE_HEADER)raw;
        if (ace->AceType != ACCESS_ALLOWED_ACE_TYPE || !sid_matches_ace(ace, sid)) continue;
        PACCESS_ALLOWED_ACE allowed = (PACCESS_ALLOWED_ACE)ace;
        if ((allowed->Mask & mask) != mask) continue;
        if (folder) {
            BYTE both = OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE;
            if ((ace->AceFlags & both) != both) continue;
        }
        found = TRUE;
        break;
    }
    return found;
}

static BOOL path_has_access(const wchar_t *path, PSID sid, DWORD mask, BOOL no_write) {
    PACL dacl = NULL;
    PSECURITY_DESCRIPTOR sd = NULL;
    DWORD rc = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &dacl, NULL, &sd);
    if (rc != ERROR_SUCCESS) return FALSE;
    DWORD attrs = GetFileAttributesW(path);
    BOOL folder = attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0;
    BOOL ok = dacl_has_access(dacl, sid, mask, folder, no_write);
    if (sd) LocalFree(sd);
    return ok;
}

static DWORD set_sid_ace(const wchar_t *path, PSID sid, DWORD mask, BYTE inheritance, BOOL replace) {
    PACL old_dacl = NULL;
    PSECURITY_DESCRIPTOR sd = NULL;
    DWORD rc = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &old_dacl, NULL, &sd);
    if (rc != ERROR_SUCCESS) return rc;
    // A null DACL means everyone has full control; adding one ACE would take the rest away.
    if (!old_dacl) {
        if (sd) LocalFree(sd);
        return ERROR_ACCESS_DENIED;
    }
    EXPLICIT_ACCESSW ea[2];
    ZeroMemory(ea, sizeof(ea));
    DWORD count = 0;
    if (replace) {
        ea[count].grfAccessPermissions = 0;
        ea[count].grfAccessMode = REVOKE_ACCESS;
        ea[count].grfInheritance = NO_INHERITANCE;
        ea[count].Trustee.TrusteeForm = TRUSTEE_IS_SID;
        ea[count].Trustee.TrusteeType = TRUSTEE_IS_WELL_KNOWN_GROUP;
        ea[count].Trustee.ptstrName = (LPWSTR)sid;
        count++;
    }
    ea[count].grfAccessPermissions = mask;
    ea[count].grfAccessMode = GRANT_ACCESS;
    ea[count].grfInheritance = inheritance;
    ea[count].Trustee.TrusteeForm = TRUSTEE_IS_SID;
    ea[count].Trustee.TrusteeType = TRUSTEE_IS_WELL_KNOWN_GROUP;
    ea[count].Trustee.ptstrName = (LPWSTR)sid;
    count++;
    PACL new_dacl = NULL;
    rc = SetEntriesInAclW(count, ea, old_dacl, &new_dacl);
    if (rc == ERROR_SUCCESS) {
        rc = SetNamedSecurityInfoW((LPWSTR)path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, new_dacl, NULL);
    }
    if (new_dacl) LocalFree(new_dacl);
    if (sd) LocalFree(sd);
    return rc;
}

static BOOL ensure_dir_access(const wchar_t *path, PSID sid, DWORD mask, BOOL no_write, BOOL must_exist) {
    DWORD attrs = GetFileAttributesW(path);
    if (attrs == INVALID_FILE_ATTRIBUTES) {
        if (must_exist) failf(L"Agents cannot run commands, because this folder is missing: %ls", path);
        return FALSE;
    }
    BOOL folder = (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0;
    if (path_has_access(path, sid, mask, no_write)) return TRUE;
    DWORD rc = set_sid_ace(path, sid, mask, folder ? (OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE) : NO_INHERITANCE, TRUE);
    if (rc != ERROR_SUCCESS) {
        failf(L"Agents cannot run commands, because Hades could not give its sandbox access to %ls (error %lu).", path, (unsigned long)rc);
    }
    return TRUE;
}

static BOOL packages_can_read(const wchar_t *path) {
    PACL dacl = NULL;
    PSECURITY_DESCRIPTOR sd = NULL;
    if (GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &dacl, NULL, &sd) != ERROR_SUCCESS) return FALSE;
    BOOL ok = FALSE;
    const wchar_t *ids[2] = {L"S-1-15-2-1", L"S-1-15-2-2"};
    for (int g = 0; g < 2 && !ok; g++) {
        PSID gs = NULL;
        if (!ConvertStringSidToSidW(ids[g], &gs)) continue;
        if (dacl) {
            for (DWORD i = 0; i < dacl->AceCount; i++) {
                PVOID raw = NULL;
                if (!GetAce(dacl, i, &raw)) continue;
                PACE_HEADER ace = (PACE_HEADER)raw;
                if (ace->AceType != ACCESS_ALLOWED_ACE_TYPE) continue;
                PACCESS_ALLOWED_ACE allowed = (PACCESS_ALLOWED_ACE)ace;
                if (EqualSid(gs, (PSID)&allowed->SidStart) && (allowed->Mask & ACCESS_READ) == ACCESS_READ) {
                    ok = TRUE;
                    break;
                }
            }
        }
        LocalFree(gs);
    }
    if (sd) LocalFree(sd);
    return ok;
}

static void ensure_readable(const wchar_t *path, PSID sid, BOOL git) {
    DWORD attrs = GetFileAttributesW(path);
    if (attrs == INVALID_FILE_ATTRIBUTES) {
        if (git) failf(L"Agents cannot run commands, because Git for Windows was not found at %ls.", path);
        failf(L"Agents cannot run commands, because a toolchain folder is missing: %ls", path);
    }
    if (path_has_access(path, sid, ACCESS_READ, FALSE)) return;
    if (packages_can_read(path)) return;
    BOOL folder = (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0;
    DWORD rc = set_sid_ace(path, sid, ACCESS_READ, folder ? (OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE) : NO_INHERITANCE, TRUE);
    if (rc != ERROR_SUCCESS) {
        failf(L"Agents cannot run commands, because Hades could not give its sandbox access to %ls (error %lu). Install it for all users, or add it as a toolchain folder in Settings.", path, (unsigned long)rc);
    }
}

// Replace a file or folder's DACL with a protected copy that keeps every other entry and gives only `sid` read access.
static DWORD protect_one(const wchar_t *path, PSID sid) {
    PACL old_dacl = NULL;
    PSECURITY_DESCRIPTOR sd = NULL;
    DWORD rc = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &old_dacl, NULL, &sd);
    if (rc != ERROR_SUCCESS) return rc;
    if (!old_dacl) {
        if (sd) LocalFree(sd);
        return ERROR_ACCESS_DENIED;
    }
    DWORD size = sizeof(ACL);
    for (DWORD i = 0; i < old_dacl->AceCount; i++) {
        PVOID raw = NULL;
        if (!GetAce(old_dacl, i, &raw)) continue;
        PACE_HEADER ace = (PACE_HEADER)raw;
        if (!sid_matches_ace(ace, sid)) size += ace->AceSize;
    }
    DWORD attrs = GetFileAttributesW(path);
    BOOL folder = attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0;
    size += (DWORD)(sizeof(ACCESS_ALLOWED_ACE) - sizeof(DWORD) + GetLengthSid(sid));
    PACL fresh = (PACL)LocalAlloc(LPTR, size);
    if (!fresh) {
        if (sd) LocalFree(sd);
        return ERROR_NOT_ENOUGH_MEMORY;
    }
    if (!InitializeAcl(fresh, size, ACL_REVISION)) {
        rc = GetLastError();
        LocalFree(fresh);
        if (sd) LocalFree(sd);
        return rc;
    }
    for (DWORD i = 0; i < old_dacl->AceCount; i++) {
        PVOID raw = NULL;
        if (!GetAce(old_dacl, i, &raw)) continue;
        PACE_HEADER ace = (PACE_HEADER)raw;
        if (sid_matches_ace(ace, sid)) continue;
        PBYTE copy = (PBYTE)LocalAlloc(LPTR, ace->AceSize);
        if (!copy) {
            rc = ERROR_NOT_ENOUGH_MEMORY;
            break;
        }
        CopyMemory(copy, ace, ace->AceSize);
        ((PACE_HEADER)copy)->AceFlags &= (BYTE)~INHERITED_ACE;
        if (!AddAce(fresh, ACL_REVISION, MAXDWORD, copy, ace->AceSize)) {
            rc = GetLastError();
            LocalFree(copy);
            break;
        }
        LocalFree(copy);
    }
    if (rc == ERROR_SUCCESS) {
        BYTE flags = folder ? (OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE) : 0;
        if (!AddAccessAllowedAceEx(fresh, ACL_REVISION, flags, ACCESS_READ, sid)) {
            rc = GetLastError();
        }
    }
    if (rc == ERROR_SUCCESS) {
        rc = SetNamedSecurityInfoW((LPWSTR)path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION | PROTECTED_DACL_SECURITY_INFORMATION, NULL, NULL, fresh, NULL);
    }
    LocalFree(fresh);
    if (sd) LocalFree(sd);
    return rc;
}

static BOOL git_is_protected(const wchar_t *path, PSID sid) {
    PACL dacl = NULL;
    PSECURITY_DESCRIPTOR sd = NULL;
    DWORD rc = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &dacl, NULL, &sd);
    if (rc != ERROR_SUCCESS) return FALSE;
    SECURITY_DESCRIPTOR_CONTROL control = 0;
    DWORD revision = 0;
    BOOL ok = sd && GetSecurityDescriptorControl(sd, &control, &revision) && (control & SE_DACL_PROTECTED) != 0
        && path_has_access(path, sid, ACCESS_READ, TRUE);
    if (sd) LocalFree(sd);
    return ok;
}

static void protect_git(const wchar_t *path, PSID sid) {
    DWORD attrs = GetFileAttributesW(path);
    if (attrs == INVALID_FILE_ATTRIBUTES) return;
    BOOL folder = (attrs & FILE_ATTRIBUTE_DIRECTORY) != 0;
    if (git_is_protected(path, sid)) return;
    DWORD rc = protect_one(path, sid);
    if (rc != ERROR_SUCCESS) {
        failf(L"Agents cannot run commands, because Hades could not protect %ls from changes (error %lu).", path, (unsigned long)rc);
    }
    if (!folder) return;
    size_t base_len = wcslen(path);
    wchar_t *pattern = (wchar_t *)malloc((base_len + 4) * sizeof(wchar_t));
    if (!pattern) return;
    wcscpy(pattern, path);
    wcscat(pattern, L"\\*");
    WIN32_FIND_DATAW found;
    HANDLE search = FindFirstFileW(pattern, &found);
    if (search == INVALID_HANDLE_VALUE) {
        free(pattern);
        return;
    }
    do {
        if (wcscmp(found.cFileName, L".") == 0 || wcscmp(found.cFileName, L"..") == 0) continue;
        size_t name_len = wcslen(found.cFileName);
        wchar_t *child = (wchar_t *)malloc((base_len + 1 + name_len + 1) * sizeof(wchar_t));
        if (!child) continue;
        wcscpy(child, path);
        wcscat(child, L"\\");
        wcscat(child, found.cFileName);
        BOOL reparse = (found.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
        DWORD crc = protect_one(child, sid);
        if (crc != ERROR_SUCCESS) {
            free(child);
            FindClose(search);
            free(pattern);
            failf(L"Agents cannot run commands, because Hades could not protect %ls from changes (error %lu).", found.cFileName, (unsigned long)crc);
        }
        if ((found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && !reparse) protect_git(child, sid);
        free(child);
    } while (FindNextFileW(search, &found));
    FindClose(search);
    free(pattern);
}

static void make_dir_if_needed(const wchar_t *path) {
    if (CreateDirectoryW(path, NULL)) return;
    DWORD err = GetLastError();
    if (err != ERROR_ALREADY_EXISTS) {
        failf(L"Agents cannot run commands, because Hades could not make the sandbox's temporary folder (error %lu).", (unsigned long)err);
    }
}

static void make_app_temp(const wchar_t *private_dir, const wchar_t *profile) {
    wchar_t low[128];
    size_t n = wcslen(profile);
    if (n >= 128) failf(L"Agents cannot run commands, because the Windows sandbox profile name is too long.");
    for (size_t i = 0; i <= n; i++) low[i] = towlower(profile[i]);
    wchar_t buf[2048];
    const wchar_t *steps[4] = {L"Packages", low, L"AC", L"Temp"};
    size_t used = 0;
    int written = _snwprintf_s(buf, 2048, _TRUNCATE, L"%ls", private_dir);
    if (written < 0) failf(L"Agents cannot run commands, because the sandbox's private folder path is too long.");
    used = (size_t)written;
    for (int i = 0; i < 4; i++) {
        written = _snwprintf_s(buf + used, 2048 - used, _TRUNCATE, L"\\%ls", steps[i]);
        if (written < 0) failf(L"Agents cannot run commands, because the sandbox's private folder path is too long.");
        used += (size_t)written;
        make_dir_if_needed(buf);
    }
}

static BOOL profile_mapping_exists(PSID sid) {
    LPWSTR text = NULL;
    if (!ConvertSidToStringSidW(sid, &text)) return FALSE;
    wchar_t key[512];
    int n = _snwprintf_s(key, 512, _TRUNCATE,
        L"Software\\Classes\\Local Settings\\Software\\Microsoft\\Windows\\CurrentVersion\\AppContainer\\Mappings\\%ls", text);
    LocalFree(text);
    if (n < 0) return FALSE;
    HKEY opened = NULL;
    LONG rc = RegOpenKeyExW(HKEY_CURRENT_USER, key, 0, KEY_READ, &opened);
    if (rc != ERROR_SUCCESS) return FALSE;
    RegCloseKey(opened);
    return TRUE;
}

static PSID derive_profile(const wchar_t *name) {
    PSID sid = NULL;
    HRESULT hr = DeriveAppContainerSidFromAppContainerName(name, &sid);
    if (FAILED(hr) || !sid) return NULL;
    return sid;
}

static PSID ensure_profile(const wchar_t *name) {
    PSID sid = derive_profile(name);
    if (sid && profile_mapping_exists(sid)) return sid;
    // Only the first command for this account creates the profile. A named mutex keeps two first commands apart.
    HANDLE lock = CreateMutexW(NULL, FALSE, L"Local\\Hades.Agent.ProfileSetup");
    if (lock) WaitForSingleObject(lock, INFINITE);
    HRESULT last = E_FAIL;
    for (int attempt = 0; attempt < 8; attempt++) {
        sid = derive_profile(name);
        if (sid && profile_mapping_exists(sid)) {
            if (lock) ReleaseMutex(lock);
            if (lock) CloseHandle(lock);
            return sid;
        }
        PSID made = NULL;
        last = CreateAppContainerProfile(name, name, L"Hades agent command sandbox", NULL, 0, &made);
        if (SUCCEEDED(last) && made) {
            if (lock) ReleaseMutex(lock);
            if (lock) CloseHandle(lock);
            return made;
        }
        Sleep(100);
    }
    if (lock) ReleaseMutex(lock);
    if (lock) CloseHandle(lock);
    failf(L"Agents cannot run commands, because Hades could not create its Windows sandbox (error 0x%08lX).", (unsigned long)last);
    return NULL;
}

static void print_sid(PSID sid) {
    LPWSTR text = NULL;
    if (!ConvertSidToStringSidW(sid, &text)) failf(L"Hades could not read the sandbox's SID (error %lu).", (unsigned long)GetLastError());
    char *utf8 = NULL;
    int n = WideCharToMultiByte(CP_UTF8, 0, text, -1, NULL, 0, NULL, NULL);
    if (n > 1) {
        utf8 = (char *)malloc((size_t)n);
        if (utf8) WideCharToMultiByte(CP_UTF8, 0, text, -1, utf8, n, NULL, NULL);
    }
    LocalFree(text);
    if (!utf8) failf(L"Hades could not read the sandbox's SID.");
    HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    DWORD wrote = 0;
    if (out != INVALID_HANDLE_VALUE && out != NULL) {
        WriteFile(out, utf8, (DWORD)(n - 1), &wrote, NULL);
        WriteFile(out, "\n", 1, &wrote, NULL);
    }
    free(utf8);
}

static int setup_local(void) {
    PSID base = ensure_profile(PROFILE_BASE);
    PSID local = ensure_profile(PROFILE_LOCAL);
    (void)base;
    LPWSTR text = NULL;
    if (!ConvertSidToStringSidW(local, &text)) failf(L"Hades could not read its local sandbox SID.");
    wchar_t args[512];
    _snwprintf_s(args, 512, _TRUNCATE, L"\"C:\\Windows\\System32\\CheckNetIsolation.exe\" LoopbackExempt -a -p=%ls", text);
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof(si));
    ZeroMemory(&pi, sizeof(pi));
    si.cb = sizeof(si);
    BOOL ok = CreateProcessW(L"C:\\Windows\\System32\\CheckNetIsolation.exe", args, NULL, NULL, FALSE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi);
    if (!ok) {
        LocalFree(text);
        failf(L"Hades could not allow local network access for its sandbox (error %lu). Run this as an administrator.", (unsigned long)GetLastError());
    }
    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 1;
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    LocalFree(text);
    if (code != 0) {
        say_wide(L"Hades could not allow local network access for its sandbox. Run this as an administrator.\n");
        return 1;
    }
    return 0;
}

static void append_arg(wchar_t **out, size_t *len, size_t *cap, const wchar_t *arg) {
    size_t need = wcslen(arg) * 2 + 4;
    if (*len + need + 1 > *cap) {
        size_t next = *cap ? *cap * 2 : 1024;
        while (next < *len + need + 1) next *= 2;
        wchar_t *grown = (wchar_t *)realloc(*out, next * sizeof(wchar_t));
        if (!grown) failf(L"Agents cannot run commands, because Windows ran out of memory.");
        *out = grown;
        *cap = next;
    }
    if (*len > 0) (*out)[(*len)++] = L' ';
    (*out)[(*len)++] = L'"';
    size_t backslashes = 0;
    for (const wchar_t *p = arg;; p++) {
        wchar_t c = *p;
        if (c == L'\\') {
            backslashes++;
            continue;
        }
        if (c == L'"') {
            for (size_t i = 0; i < backslashes * 2 + 1; i++) (*out)[(*len)++] = L'\\';
            (*out)[(*len)++] = L'"';
            backslashes = 0;
            continue;
        }
        if (c == L'\0') {
            for (size_t i = 0; i < backslashes * 2; i++) (*out)[(*len)++] = L'\\';
            break;
        }
        for (size_t i = 0; i < backslashes; i++) (*out)[(*len)++] = L'\\';
        backslashes = 0;
        (*out)[(*len)++] = c;
    }
    (*out)[(*len)++] = L'"';
    (*out)[(*len)] = L'\0';
}

int wmain(int argc, wchar_t **argv) {
    if (argc == 2 && wcscmp(argv[1], L"--setup-local") == 0) return setup_local();
    if (argc == 2 && wcscmp(argv[1], L"--print-local-sid") == 0) {
        PSID local = ensure_profile(PROFILE_LOCAL);
        print_sid(local);
        return 0;
    }
    const wchar_t *worktree = NULL;
    const wchar_t *private_dir = NULL;
    const wchar_t *mode = L"read";
    const wchar_t *network = L"none";
    const wchar_t *git_root = NULL;
    const wchar_t *toolchains[64];
    int toolchain_count = 0;
    int child_at = -1;
    for (int i = 1; i < argc; i++) {
        if (wcscmp(argv[i], L"--") == 0) {
            child_at = i + 1;
            break;
        }
        if (i + 1 >= argc) failf(L"Agents cannot run commands, because the Windows sandbox was given an incomplete option.");
        const wchar_t *value = argv[++i];
        if (wcscmp(argv[i - 1], L"--worktree") == 0) worktree = value;
        else if (wcscmp(argv[i - 1], L"--private") == 0) private_dir = value;
        else if (wcscmp(argv[i - 1], L"--mode") == 0) mode = value;
        else if (wcscmp(argv[i - 1], L"--network") == 0) network = value;
        else if (wcscmp(argv[i - 1], L"--git") == 0) git_root = value;
        else if (wcscmp(argv[i - 1], L"--toolchain") == 0) {
            if (toolchain_count >= 64) failf(L"Agents cannot run commands, because there are too many toolchain folders for the Windows sandbox.");
            toolchains[toolchain_count++] = value;
        } else failf(L"Agents cannot run commands, because the Windows sandbox was given an unknown option.");
    }
    if (!worktree || !private_dir || !git_root || child_at < 0 || child_at >= argc) {
        failf(L"Agents cannot run commands, because the Windows sandbox was not given a command to run.");
    }
    BOOL writable = wcscmp(mode, L"write") == 0;
    if (!writable && wcscmp(mode, L"read") != 0) failf(L"Agents cannot run commands, because the Windows sandbox was given an unknown mode.");
    BOOL local = wcscmp(network, L"local") == 0;
    BOOL full = wcscmp(network, L"full") == 0;
    if (!local && !full && wcscmp(network, L"none") != 0) failf(L"Agents cannot run commands, because the Windows sandbox was given an unknown network choice.");
    PSID sid = ensure_profile(local ? PROFILE_LOCAL : PROFILE_BASE);

    ensure_readable(git_root, sid, TRUE);
    for (int i = 0; i < toolchain_count; i++) ensure_readable(toolchains[i], sid, FALSE);
    ensure_dir_access(private_dir, sid, ACCESS_WRITE, FALSE, TRUE);
    ensure_dir_access(worktree, sid, writable ? ACCESS_WRITE : ACCESS_READ, !writable, TRUE);
    make_app_temp(private_dir, local ? PROFILE_LOCAL : PROFILE_BASE);

    size_t wlen = wcslen(worktree);
    wchar_t *dot_git = (wchar_t *)malloc((wlen + 6) * sizeof(wchar_t));
    if (!dot_git) failf(L"Agents cannot run commands, because Windows ran out of memory.");
    wcscpy(dot_git, worktree);
    wcscat(dot_git, L"\\.git");
    protect_git(dot_git, sid);
    free(dot_git);

    SID_AND_ATTRIBUTES capabilities[2];
    PSID internet_sid = NULL;
    PSID home_sid = NULL;
    SECURITY_CAPABILITIES sc;
    ZeroMemory(&sc, sizeof(sc));
    sc.AppContainerSid = sid;
    if (full) {
        if (!ConvertStringSidToSidW(L"S-1-15-3-1", &internet_sid) || !ConvertStringSidToSidW(L"S-1-15-3-3", &home_sid)) {
            failf(L"Agents cannot run commands, because Hades could not prepare network access for its sandbox (error %lu).", (unsigned long)GetLastError());
        }
        capabilities[0].Sid = internet_sid;
        capabilities[0].Attributes = SE_GROUP_ENABLED;
        capabilities[1].Sid = home_sid;
        capabilities[1].Attributes = SE_GROUP_ENABLED;
        sc.Capabilities = capabilities;
        sc.CapabilityCount = 2;
    }

    size_t attr_size = 0;
    InitializeProcThreadAttributeList(NULL, 1, 0, &attr_size);
    LPPROC_THREAD_ATTRIBUTE_LIST attrs = (LPPROC_THREAD_ATTRIBUTE_LIST)HeapAlloc(GetProcessHeap(), 0, attr_size);
    if (!attrs || !InitializeProcThreadAttributeList(attrs, 1, 0, &attr_size)) {
        failf(L"Agents cannot run commands, because Hades could not prepare its Windows sandbox (error %lu).", (unsigned long)GetLastError());
    }
    if (!UpdateProcThreadAttribute(attrs, 0, PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES, &sc, sizeof(sc), NULL, NULL)) {
        failf(L"Agents cannot run commands, because Hades could not prepare its Windows sandbox (error %lu).", (unsigned long)GetLastError());
    }

    wchar_t *cmdline = NULL;
    size_t cmd_len = 0, cmd_cap = 0;
    for (int i = child_at; i < argc; i++) append_arg(&cmdline, &cmd_len, &cmd_cap, argv[i]);

    HANDLE hin = GetStdHandle(STD_INPUT_HANDLE);
    HANDLE hout = GetStdHandle(STD_OUTPUT_HANDLE);
    HANDLE herr = GetStdHandle(STD_ERROR_HANDLE);
    HANDLE opened[3] = {NULL, NULL, NULL};
    HANDLE *hs[3] = {&hin, &hout, &herr};
    for (int i = 0; i < 3; i++) {
        HANDLE h = *hs[i];
        if (h == NULL || h == INVALID_HANDLE_VALUE) {
            h = CreateFileW(L"NUL", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
            opened[i] = h;
            *hs[i] = h;
        }
        if (h != NULL && h != INVALID_HANDLE_VALUE) SetHandleInformation(h, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
    }
    STARTUPINFOEXW si;
    ZeroMemory(&si, sizeof(si));
    si.StartupInfo.cb = sizeof(si);
    si.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    si.StartupInfo.hStdInput = hin;
    si.StartupInfo.hStdOutput = hout;
    si.StartupInfo.hStdError = herr;
    si.lpAttributeList = attrs;
    PROCESS_INFORMATION pi;
    ZeroMemory(&pi, sizeof(pi));
    if (!CreateProcessW(argv[child_at], cmdline, NULL, NULL, TRUE,
            EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT | CREATE_SUSPENDED | CREATE_NO_WINDOW,
            NULL, worktree, &si.StartupInfo, &pi)) {
        DWORD err = GetLastError();
        for (int i = 0; i < 3; i++) if (opened[i]) CloseHandle(opened[i]);
        failf(L"Agents cannot run commands, because Git Bash could not start inside the Windows sandbox (error %lu). Check that Git for Windows is installed at %ls.", (unsigned long)err, git_root);
    }
    HANDLE job = CreateJobObjectW(NULL, NULL);
    if (job) {
        JOBOBJECT_EXTENDED_LIMIT_INFORMATION jeli;
        ZeroMemory(&jeli, sizeof(jeli));
        jeli.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        SetInformationJobObject(job, JobObjectExtendedLimitInformation, &jeli, sizeof(jeli));
        if (!AssignProcessToJobObject(job, pi.hProcess)) {
            DWORD err = GetLastError();
            TerminateProcess(pi.hProcess, 125);
            CloseHandle(pi.hThread);
            CloseHandle(pi.hProcess);
            if (job) CloseHandle(job);
            for (int i = 0; i < 3; i++) if (opened[i]) CloseHandle(opened[i]);
            failf(L"Agents cannot run commands, because Windows would not keep the sandbox's processes together (error %lu).", (unsigned long)err);
        }
    }
    ResumeThread(pi.hThread);
    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 1;
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    if (job) CloseHandle(job);
    for (int i = 0; i < 3; i++) if (opened[i]) CloseHandle(opened[i]);
    DeleteProcThreadAttributeList(attrs);
    HeapFree(GetProcessHeap(), 0, attrs);
    free(cmdline);
    if (internet_sid) LocalFree(internet_sid);
    if (home_sid) LocalFree(home_sid);
    if (code == 0xC0000142u) {
        say_wide(L"Agents cannot run commands, because Git Bash could not start inside the Windows sandbox. Update Git for Windows to 2.98 or a build with AppContainer support.\n");
        return 125;
    }
    return (int)code;
}
