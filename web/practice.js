// Only a deliberate click in the trainer may start a fullscreen session.
(() => {
    "use strict";
    const canvas = document.getElementById("canvas");
    let notify;
    let generation = 0;
    const active = () => document.fullscreenElement === canvas;
    const supported = () => typeof navigator.keyboard?.lock === "function";

    const idle = () => supported() ? "windowed" : "limited";
    let state = idle();

    function publish(next) {
        state = next;
        notify?.(next, active());
    }

    function release() {
        ++generation;
        navigator.keyboard?.unlock?.();
    }

    async function capture() {
        const id = ++generation;
        if (!supported()) return publish("unsupported");
        publish("requesting");
        try {
            await navigator.keyboard.lock();
            if (id === generation && active()) publish("locked");
        } catch {
            if (id === generation && active()) publish("denied");
        }
    }

    document.addEventListener("fullscreenchange", () => {
        if (active()) {
            canvas.focus();
            capture();
        } else {
            release();
            publish(idle());
        }
    });
    document.addEventListener("visibilitychange", () => {
        if (!active()) return;
        if (document.hidden) {
            release();
            publish("suspended");
        } else if (state === "suspended") {
            capture();
        }
    });
    window.addEventListener("pagehide", release);

    window.PracticeScreen = {
        watch(callback) {
            notify = callback;
            queueMicrotask(() => publish(state));
        },
        async setFullscreen(enable) {
            if (enable === active()) return;
            try {
                if (enable) {
                    await canvas.requestFullscreen();
                } else {
                    await document.exitFullscreen();
                }
            } catch {
                if (!active()) publish("failed");
            }
        },
    };
})();
