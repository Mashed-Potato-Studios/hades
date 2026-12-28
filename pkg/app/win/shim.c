// The Windows SDK's inline wide-character helpers reference this run-time flag. Clang does not
// emit the header's alternatename pragma, so provide the weak value here for the link.
__declspec(selectany) int _Avx2WmemEnabled = 0;
