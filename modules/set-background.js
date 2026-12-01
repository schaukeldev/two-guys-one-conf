// usage: osascript -l JavaScript set-background.js <picture>
// sets the picture on every screen through NSWorkspace, in-process. the System Events way
// needs an automation permission per account, which can be missed or denied and then
// fails silently
ObjC.import("AppKit");
function run(argv) {
  const url = $.NSURL.fileURLWithPath(argv[0]);
  const workspace = $.NSWorkspace.sharedWorkspace;
  const screens = $.NSScreen.screens;
  for (let i = 0; i < screens.count; i++) {
    workspace.setDesktopImageURLForScreenOptionsError(
      url, screens.objectAtIndex(i), $.NSDictionary.dictionary, null);
  }
  return "background set on " + screens.count + " screen(s): " + argv[0];
}
