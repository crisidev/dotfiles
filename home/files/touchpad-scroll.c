/*
 * Scales two-finger touchpad scrolling in GNOME Shell, which has no setting
 * for it (mutter merge requests for one have been open since 2021).
 *
 * Mutter reads the amount of every touchpad scroll through
 * libinput_event_pointer_get_scroll_value(). Preloaded into gnome-shell only
 * (see programs/touchpad-scroll.nix), this wraps that call and scales the
 * value of finger-scroll events. Mouse wheels (read through the v120 call),
 * TrackPoints and gestures are left alone. A value of 0 ends a kinetic
 * scroll and stays 0.
 *
 * The factor follows the speed of the fingers, as on macOS: slow movements
 * get TOUCHPAD_SCROLL_FACTOR, for precise scrolling, and fast flicks
 * TOUCHPAD_SCROLL_FAST_FACTOR (the same by default, for a constant factor),
 * with a smooth ramp between SLOW_SPEED and FAST_SPEED. Apps derive kinetic
 * scrolling from these values, so flicks also coast further.
 *
 * It only declares the few libinput symbols it uses and looks them up at
 * run time, so it builds without libinput and links nothing but libc.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

struct libinput_event;
struct libinput_event_pointer;

/* enum libinput_event_type, stable ABI */
#define LIBINPUT_EVENT_POINTER_SCROLL_FINGER 405

/*
 * Finger speeds, in libinput units (1/1000 inch of finger travel) per
 * millisecond: about 25 mm/s, where the factor starts to rise, and about
 * 200 mm/s, where it reaches the fast factor.
 */
#define SLOW_SPEED 1.0
#define FAST_SPEED 8.0

/* A pause longer than this starts a new movement */
#define GAP_US 100000
/* Event interval assumed for the first event of a movement */
#define FIRST_INTERVAL_MS 8.0
/* Weight of the newest event in the smoothed speed */
#define SMOOTHING 0.4

typedef double (*scroll_value_fn)(struct libinput_event_pointer *, int);
typedef struct libinput_event *(*base_event_fn)(struct libinput_event_pointer *);
typedef int (*event_type_fn)(struct libinput_event *);
typedef uint64_t (*time_fn)(struct libinput_event_pointer *);

static double slow_factor = 1.0;
static double fast_factor = 1.0;

static scroll_value_fn real_scroll_value;
static base_event_fn base_event;
static event_type_fn event_type;
static time_fn event_time;

/* Per axis (vertical, horizontal). Only mutter's input thread calls in. */
static struct {
    uint64_t last_us;
    double speed;
    /* The last answer, for a repeated call about the same event */
    struct libinput_event_pointer *event;
    uint64_t event_us;
    double result;
} axes[2];

static void lookup(void)
{
    if (!real_scroll_value)
        real_scroll_value = (scroll_value_fn)dlsym(RTLD_NEXT, "libinput_event_pointer_get_scroll_value");
    if (!base_event)
        base_event = (base_event_fn)dlsym(RTLD_NEXT, "libinput_event_pointer_get_base_event");
    if (!event_type)
        event_type = (event_type_fn)dlsym(RTLD_NEXT, "libinput_event_get_type");
    if (!event_time)
        event_time = (time_fn)dlsym(RTLD_NEXT, "libinput_event_pointer_get_time_usec");
}

static double parse_factor(const char *name, double fallback)
{
    const char *value = getenv(name);
    if (!value)
        return fallback;

    char *end;
    double parsed = strtod(value, &end);
    unsetenv(name);
    return end != value && parsed > 0.0 && parsed <= 10.0 ? parsed : fallback;
}

/*
 * Drops this library from LD_PRELOAD, so that apps and Xwayland started
 * from the shell don't load it too.
 */
static void scrub_preload(void)
{
    const char *preload = getenv("LD_PRELOAD");
    Dl_info info;
    if (!preload || !dladdr((void *)scrub_preload, &info) || !info.dli_fname)
        return;

    char *copy = strdup(preload);
    char *kept = calloc(strlen(preload) + 1, 1);
    if (!copy || !kept) {
        free(copy);
        free(kept);
        return;
    }

    char *saveptr = NULL;
    for (char *entry = strtok_r(copy, ": ", &saveptr); entry; entry = strtok_r(NULL, ": ", &saveptr)) {
        if (strcmp(entry, info.dli_fname) == 0)
            continue;
        if (*kept)
            strcat(kept, ":");
        strcat(kept, entry);
    }

    if (*kept)
        setenv("LD_PRELOAD", kept, 1);
    else
        unsetenv("LD_PRELOAD");

    free(copy);
    free(kept);
}

__attribute__((constructor)) static void init(void)
{
    slow_factor = parse_factor("TOUCHPAD_SCROLL_FACTOR", 1.0);
    fast_factor = parse_factor("TOUCHPAD_SCROLL_FAST_FACTOR", slow_factor);

    scrub_preload();
    lookup();
}

static double magnitude(double value)
{
    return value < 0.0 ? -value : value;
}

/* The factor for a finger speed, in units per millisecond */
static double factor_at(double speed)
{
    if (fast_factor == slow_factor)
        return slow_factor;

    double t = (speed - SLOW_SPEED) / (FAST_SPEED - SLOW_SPEED);
    if (t <= 0.0)
        return slow_factor;
    if (t >= 1.0)
        return fast_factor;

    t = t * t * (3.0 - 2.0 * t);
    return slow_factor + (fast_factor - slow_factor) * t;
}

static double scale(struct libinput_event_pointer *event, int axis, double value)
{
    if (fast_factor == slow_factor || !event_time)
        return value * slow_factor;

    int i = axis == 1 ? 1 : 0;
    uint64_t now = event_time(event);

    if (axes[i].event == event && axes[i].event_us == now)
        return axes[i].result;

    if (value == 0.0) {
        /* The fingers stopped or lifted: the next movement starts afresh. */
        axes[i].last_us = 0;
        axes[i].speed = 0.0;
    } else if (axes[i].last_us == 0 || now <= axes[i].last_us || now - axes[i].last_us > GAP_US) {
        axes[i].speed = magnitude(value) / FIRST_INTERVAL_MS;
        axes[i].last_us = now;
    } else {
        double interval = (double)(now - axes[i].last_us) / 1000.0;
        if (interval < 2.0)
            interval = 2.0;
        axes[i].speed += SMOOTHING * (magnitude(value) / interval - axes[i].speed);
        axes[i].last_us = now;
    }

    axes[i].event = event;
    axes[i].event_us = now;
    axes[i].result = value * factor_at(axes[i].speed);
    return axes[i].result;
}

double libinput_event_pointer_get_scroll_value(struct libinput_event_pointer *event, int axis)
{
    /* Called by mutter, so libinput is loaded by now even if it wasn't at init. */
    if (!real_scroll_value || !base_event || !event_type || !event_time)
        lookup();
    if (!real_scroll_value)
        return 0.0;

    double value = real_scroll_value(event, axis);
    if ((slow_factor != 1.0 || fast_factor != 1.0) && base_event && event_type &&
        event_type(base_event(event)) == LIBINPUT_EVENT_POINTER_SCROLL_FINGER)
        value = scale(event, axis, value);

    return value;
}
