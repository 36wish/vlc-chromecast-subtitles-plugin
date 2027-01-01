/* play PORT MEDIA [-- option...] [TIME COMMAND [ARGUMENT]]...
 * Plays MEDIA on the Chromecast at 127.0.0.1:PORT with libvlc, until the end.
 * Options start with "-" and go to VLC. Commands run TIME seconds after the start:
 * seek SECONDS, sub TRACK, nosub, add SUBTITLE_FILE, pause, play, cast, uncast, stop.
 * With "local" as the first command at time 0, it starts without the Chromecast. */
#ifdef _WIN32
# include <windows.h>
# define FILE_URL "file:///Z:"
#else
# include <time.h>
# include <unistd.h>
# define FILE_URL "file://"
# define Sleep(ms) usleep((ms) * 1000)
static unsigned GetTickCount(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000 + t.tv_nsec / 1000000;
}
#endif
#include <vlc_common.h>
#include <vlc_renderer_discovery.h>
#include <vlc/vlc.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv)
{
    char http[64], uri[64];
    const char *args[40] = { "--no-video-title-show", "-vvv", "--aout=adummy", "--vout=vdummy",
        "--text-renderer=freetype", "--sout-chromecast-show-perf-warning=0", http };
    int n = 7, i = 3;

    setvbuf(stdout, NULL, _IONBF, 0);
    snprintf(http, sizeof http, "--sout-chromecast-http-port=%d", atoi(argv[1]) + 1);
    snprintf(uri, sizeof uri, "chromecast://127.0.0.1:%s", argv[1]);
    while (i < argc && argv[i][0] == '-' && n < 39)
        args[n++] = argv[i++];

    libvlc_instance_t *vlc = libvlc_new(n, args);
    if (!vlc)
        return 2;
    libvlc_media_t *media = libvlc_media_new_path(vlc, argv[2]);
    libvlc_media_player_t *player = libvlc_media_player_new_from_media(media);
    libvlc_renderer_item_t *chromecast = (void *)vlc_renderer_item_new("chromecast", "Test", uri, NULL, "cc_demux", NULL, 3);

    if (i + 1 < argc && !strcmp(argv[i + 1], "local"))
        i += 2;
    else
        libvlc_media_player_set_renderer(player, chromecast);
    libvlc_media_player_play(player);

    unsigned start = GetTickCount();
    for (;;)
    {
        double now = (GetTickCount() - start) / 1000.;
        while (i + 1 < argc && atof(argv[i]) <= now)
        {
            const char *command = argv[i + 1], *arg = i + 2 < argc ? argv[i + 2] : "";
            int used = 2;
            printf("%.2f %s\n", now, command);
            if (!strcmp(command, "seek"))
                libvlc_media_player_set_time(player, atoi(arg) * 1000), used = 3;
            else if (!strcmp(command, "sub"))
            {
                int k = atoi(arg), id = -1;
                libvlc_track_description_t *list = libvlc_video_get_spu_description(player);
                for (libvlc_track_description_t *d = list; d; d = d->p_next)
                    if (d->i_id >= 0 && --k == 0)
                        id = d->i_id;
                libvlc_track_description_list_release(list);
                libvlc_video_set_spu(player, id), used = 3;
            }
            else if (!strcmp(command, "nosub"))
                libvlc_video_set_spu(player, -1);
            else if (!strcmp(command, "add"))
            {
                char file[400];
                snprintf(file, sizeof file, FILE_URL "%s", arg);
                libvlc_media_player_add_slave(player, libvlc_media_slave_type_subtitle, file, true), used = 3;
            }
            else if (!strcmp(command, "pause") || !strcmp(command, "play"))
                libvlc_media_player_set_pause(player, command[1] == 'a');
            else if (!strcmp(command, "cast"))
                libvlc_media_player_set_renderer(player, chromecast);
            else if (!strcmp(command, "uncast"))
                libvlc_media_player_set_renderer(player, NULL);
            else if (!strcmp(command, "stop"))
                libvlc_media_player_stop(player);
            i += used;
        }
        libvlc_state_t state = libvlc_media_player_get_state(player);
        if (now > 1 && (state == libvlc_Stopped || state == libvlc_Ended || state == libvlc_Error))
            break;
        Sleep(20);
    }
    libvlc_media_player_stop(player);
    libvlc_media_player_release(player);
    libvlc_media_release(media);
    vlc_renderer_item_release((void *)chromecast);
    libvlc_release(vlc);
    puts("clean exit");
    return 0;
}
