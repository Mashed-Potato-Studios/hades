#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
int32_t hades_folder_start(void); int32_t hades_folder_poll(uint8_t *, uint64_t); void hades_folder_stop(void);
int main(int n, char **a) {
    uint8_t out[4096]; int32_t r = 0; int most = n > 1 ? atoi(a[1]) : 30;
    printf("start %d\n", hades_folder_start());
    for (int i = 0; i < most * 10 && !(r = hades_folder_poll(out, sizeof out)); i++) usleep(100000);
    printf("answer %d %.*s\n", r, r > 0 ? r : 0, out); hades_folder_stop(); return 0;
}
