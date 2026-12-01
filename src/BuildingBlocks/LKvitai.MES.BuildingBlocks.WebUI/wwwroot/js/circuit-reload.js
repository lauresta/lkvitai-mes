// Blazor Server (.NET 8) shows "Could not reconnect to the server. Reload the page..." when the server is up again
// but no longer knows this tab's circuit - every release restarts the WebUI containers. The tab is dead at that point
// (any click ends in "Circuit not initialized"), so reload it, as .NET 9 does on its own. "Reconnection failed" (the
// server is still down after all retries) keeps the default dialog with its Retry button.
(function () {
    var dialogId = 'components-reconnect-modal';

    function watch(dialog) {
        new MutationObserver(function () {
            if (dialog.textContent.indexOf('Could not reconnect to the server') !== -1) location.reload();
        }).observe(dialog, { childList: true, subtree: true, characterData: true });
    }

    // The default dialog is appended to <body> on the first disconnect and kept afterwards.
    var existing = document.getElementById(dialogId);
    if (existing) { watch(existing); return; }
    var bodyObserver = new MutationObserver(function () {
        var dialog = document.getElementById(dialogId);
        if (!dialog) return;
        bodyObserver.disconnect();
        watch(dialog);
    });
    bodyObserver.observe(document.body, { childList: true });
})();
