(function () {
    "use strict";

    if (window.AirCard && window.AirCard.version === 1) {
        return;
    }

    const events = new Map();

    window.AirCard = {
        version: 1,

        call(method, params) {
            return window.webkit.messageHandlers.aircard.postMessage({
                v: 1,
                method: method,
                params: params || {}
            }).then(function (r) {
                if (r && r.ok) {
                    return r.data;
                }

                throw (r && r.error) || { code: "UNKNOWN" };
            });
        },

        on(event, handler) {
            if (typeof event !== "string" || typeof handler !== "function") {
                return;
            }

            if (!events.has(event)) {
                events.set(event, new Set());
            }

            events.get(event).add(handler);

            return function () {
                window.AirCard.off(event, handler);
            };
        },

        off(event, handler) {
            const listeners = events.get(event);

            if (!listeners) {
                return;
            }

            if (handler === undefined) {
                events.delete(event);
                return;
            }

            listeners.delete(handler);

            if (listeners.size === 0) {
                events.delete(event);
            }
        },

        _emit(event, data) {
            const listeners = events.get(event);

            if (!listeners) {
                return;
            }

            Array.from(listeners).forEach(function (handler) {
                try {
                    handler(data);
                } catch (error) {
                    console.error("[AirCard] Event handling failed:", event, error);
                }
            });
        }
    };
})();
