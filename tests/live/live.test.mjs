// Live test of Lyrics Color inside the real Spotify desktop app (Windows), through the DevTools protocol.
//
// Not part of CI: it needs Spotify, a logged-in account, network and the extension
// applied with Spicetify. Start it with run-live.ps1, which opens Spotify with the
// debugging port and closes it again afterwards:
//
//   powershell -ExecutionPolicy Bypass -File tests\live\run-live.ps1
//
// It plays a song, so whatever is playing stops. What the extension saved is written
// back at the end, and the track that was playing is put back, paused.
// harness.mjs is shared, unchanged, with the other extensions of the family.

import { runLive } from './harness.mjs';
import section from './lyrics-color.section.mjs';

await runLive([section]);
