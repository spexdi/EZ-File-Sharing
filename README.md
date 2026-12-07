EZ File Sharing


So I know the basics of POWERSHELL and I used to be pretty damn amazing with BATCH, but one day I got fed up with the constant issues of sharing folders on a family wifi between laptops.

Drank a few beers, chatted with Gemini, fixed by Claude and myself, and this is what I cooked up:

Run install.bat

It will elevate, and then apply all the settings needed to start the file-sharing (Restart required)
 * Tailscale compatibility embedded, install TailScale before running this script
 * It will then install a right-click module to add/remove folders to share
 * Installed Desktop Icon will display list of shared folders and allow you to disable
 
It will then install both a right-click option as well as a desktop Manager.

- The desktop manager is an easy way to view and revoke shared folders.
- The right click "EZ Share Toggle" option will do what it says: turn on tge off and off the on.
