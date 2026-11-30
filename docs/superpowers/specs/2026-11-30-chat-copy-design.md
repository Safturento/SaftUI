# Chat copy: copy a message and copy a link

**Asked (owner, 2026-11-30):** "can you add the ability to copy a chat message from in the chat and also to be able to copy a link? I don't think you actually have the ability to copy to clipboard but most addons just open the message in a copyable and uneditable edit box pop up"

Addons can't write the clipboard (`CopyToClipboard` is Blizzard-only), so both features open SaftUI's copy dialog: a popup with a read-only edit box, its text selected, so Ctrl+C copies it.

The owner was away; the choices below were made without a brainstorm round and are open to change after the in-game check.

## Decisions

1. **One copy dialog in Core** (`st:ShowCopyDialog(title, text)`, `SaftUI-Core/utilities.lua`). It is Blizzard's StaticPopup like `/link`'s today, and `/link` moves onto it. Text selected, focused, typing puts the text back (the dialog's `EditBoxOnTextChanged` key, never `SetScript`: the 2026-11-09 followup), Escape and Close hide it. A hint line under the title: "Press Ctrl+C to copy." It sets `maxLetters = 0` and `editBoxWidth = 350` itself: Blizzard's `SetupEditBox` (`Blizzard_StaticPopup_Game/GameDialog.lua`) only calls `SetMaxLetters` when the dialog has a `maxLetters`, so without one the box keeps the last dialog's limit (24 after a rename popup) and cuts long text. `/link` had that bug too.
2. **Copy a message: a copy icon on the hovered line.** While the cursor is over a chat window, a small copy icon (Lucide `copy`) shows at the left of the message line under it, in the chat's padding gutter. Clicking it opens the dialog ("Copy message") with that line's text as plain text: colors, textures and atlases removed, hyperlinks reduced to their shown text (`[Item Name]`, `[Player]`), `||` to `|`. The line is the one Blizzard's chat frame draws (`frame.visibleLines`, one font string per message, read only, `Blizzard_SharedXML/ScrollingMessageFrame.lua`), so the copy is the line as shown, timestamp and sender included. No icon on an empty line, a line faded out (alpha 0), or a line whose text is a secret value (retail).
   - Why a hover icon and not a click on the timestamp: Blizzard's timestamp is plain text in the message, and making it clickable means rewriting every message (a pre-hook on `AddMessage`, which taint rule 2 rules out, or a message filter, which only sees the body after the sender). A hover icon needs nothing on Blizzard's frames but reads.
   - Nothing is written onto the chat frames: SaftUI's own button (parented to UIParent) and a driver frame with a throttled `OnUpdate` (every 0.05 s) that finds the hovered line by the cursor and the lines' rects.
3. **Copy a link: URLs in chat become links.** A message event filter (`ChatFrameUtil.AddMessageEventFilter`, else `ChatFrame_AddMessageEventFilter`) on the player chat events turns each URL in the message body into `|cff00adef|Haddon:SaftUI:url:<url>|h[<url>]|h|r` (SaftUI's blue). Clicking it opens the dialog ("Copy link") with the URL. Blizzard routes `addon:` links to `EventRegistry`'s `"SetItemRef"` event (`LinkTypes.AddOn`, `Blizzard_UIPanels_Game/Shared/ItemRefHandlersShared.lua`, both branches), and SaftUI listens there; it never hooks `SetItemRef`. A body that is a secret value is passed through unchanged.
   - What counts as a URL: `scheme://…`, `www.…`, and a bare `host.tld/…` or `host.tld` for a short list of TLDs (com net org gg io tv be co us uk de gl ly me app dev). Text inside an existing hyperlink (`|H…|h…|h`) is never touched. Trailing `.,!?;:)` are left out of the URL.
4. **Options.** Two toggles on Chat's General tab, both on by default: "Copy button" (`chat.copy.lines`) and "Clickable links" (`chat.copy.urls`). Turning one off takes effect at once (the button stops showing; the filter returns early).

## Out of scope

Copying the whole chat history (ElvUI's copy chat window), temporary whisper windows (ChatFrame11 and up: not skinned today, see the 2026-11-15 followup; the icon covers ChatFrame1 to NUM_CHAT_WINDOWS), and auto-closing the dialog on Ctrl+C.

## In-game check

1. Hover a chat line: the copy icon at its left; click it: the dialog shows the line as plain text, selected; Ctrl+C, paste in the chat box.
2. Hover off the chat: the icon hides. Faded-out lines show no icon.
3. Someone (or you, `/s https://example.com and www.wowhead.com`) posts URLs: they show blue and bracketed; click one: the dialog with the URL.
4. An item link in the same message still works; `/link` still works.
5. Turn each toggle off: no icon / plain URLs on new messages.
