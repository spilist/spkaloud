# Design references

Source review for local feedback with an agent. These are pinned upstream snapshots. We inspected relevant source and license files, including only the public integration for some services. The list is a sample, not a census. No third-party recorder code or binaries are embedded.

The unit of work is a checkable observation. Preserve what was said and shown, minimize what needs to leave the Mac and allow the same interaction to be checked after a change. Skip automatic transcription, model accounts, ambient recording and hosted uploads.

| Snapshot | License¹ | Focus | Decision |
|---|---|---|---|
| [magnuslandahl/FeedbackRecorder](https://github.com/magnuslandahl/FeedbackRecorder/tree/2296fdff8b8a045a0e64c095058e5c30dfaa4e51) | MIT | keyframes.js | Measure local changes as well as whole scenes. Look just past a click. |
| [saasguy123/videofeedback](https://github.com/saasguy123/videofeedback/tree/42181f945744d780bf3f7f95ee6da71ab4a5223c) | MIT | LiveStillSampler.swift | Keep timestamps and strengths in a bounded cadence. Discard pixels. |
| [clipy-recorder/claude-code-screen-recorder](https://github.com/clipy-recorder/claude-code-screen-recorder/tree/a6dcbf941f6db62002c54a484930bf3f1fb573be) | Apache-2.0 | agent integration | Give agents an entry point to local evidence. Keep raw sessions out of reports. |
| [theguysaccount/tellscreen](https://github.com/theguysaccount/tellscreen/tree/9d4352f604441999aee785d76cb64d9dc27ec8d4) | MIT | skill | Scope a review to a specific capture and task. |
| [FlicLabs/tellscreen-mcp](https://github.com/FlicLabs/tellscreen-mcp/tree/23c061057954a70328ab8dff3f1624302e6c7a92) | MIT | MCP wrapper | Keep file handoff possible without the upload and account. |
| [testedmedia/loom-feedback](https://github.com/testedmedia/loom-feedback/tree/adbb60c043c42a224d75bf8e1f20aacffc804638) | MIT | agent workflow | Attach evidence times to findings. Require the original sound for spoken intent. |
| [richardoyelabi/feedback-collector](https://github.com/richardoyelabi/feedback-collector/tree/6e60c89b6f5146a703161a9b8f104a4355bbcd51) | MIT | selection.py | Separate nearby bursts from unrelated moments. Report limits. |
| [gabosarmiento/demotape](https://github.com/gabosarmiento/demotape/tree/b268f1bcbf13ece000bf79f25b01def237573579) | MIT | FocusTimeline.swift | Preserve context on either side of a pointer action. Avoid automatic zoom. |
| [p0deje/Maccy](https://github.com/p0deje/Maccy/tree/4f63376667ef8f104f3e211d615551b1983df0ef) | MIT | History.swift | Make a particular recent item selectable. Keep one open implementation. |
| [vucetica/screensnipe](https://github.com/vucetica/screensnipe/tree/61418a848df1ef2183c7208f1097d42ec45fa233) | MIT | VideoTrimBarView.swift | Bucket samples by view width and let both range ends move. |
| [jsattler/BetterCapture](https://github.com/jsattler/BetterCapture/tree/1f631422065acf80f8029f35a3c0d112ecb21d9f) | MIT | RecordingSession.swift | Preserve incomplete media separately. |
| [lihaoyun6/QuickRecorder](https://github.com/lihaoyun6/QuickRecorder/tree/e82051787f013ec2e811fcceab2d7de80e9d4dbe) | AGPL-3.0 | RecordEngine.swift | Keep selection boundaries visible. Never fall back to a larger target. |
| [OMARVII/Shotnix](https://github.com/OMARVII/Shotnix/tree/992ffe8a5dab791e321f01ad7a795506284ea6d7) | MIT | AnnotationRenderer.swift | Burn an opaque area into a copy. Keep the source intact. |
| [Nonstrict-hq/ScreenCaptureKit-Recording-example](https://github.com/Nonstrict-hq/ScreenCaptureKit-Recording-example/tree/5387e82340d961302cef4550178e211fd7f49d22) | MIT | sckrecording/main.swift | Give the last static frame real duration. |
| [CapSoftware/Cap](https://github.com/CapSoftware/Cap/tree/f23d7b34a7e2a1a0b3e613d4b195cf9fb19cc090) | mixed AGPL / MIT | crates/verify/tests/crash.rs | Exercise fragment recovery with a cut file. |
| [Anil-matcha/open-skydive](https://github.com/Anil-matcha/open-skydive/tree/2cf394e8f935f0ac3c2e3b9047c1d0f1460cc88b) | MIT | CapturePlanTests.swift | Treat cancellation as terminal. |
| [AGIHunt/blurt](https://github.com/AGIHunt/blurt/tree/d94dc3ce8c9162b35f1b20d730407914847f5af8) | MIT | capture.rs | Route evidence to a project explicitly. |
| [obsproject/obs-studio](https://github.com/obsproject/obs-studio/tree/c7d09b945cc7dd2d7484a806ee3868b22cb9ab73) | GPL-2.0+ | mac-capture and replay buffer | Retain context near an incident within an explicit recording. Skip background capture. |
| [rrweb-io/rrweb](https://github.com/rrweb-io/rrweb/tree/ec5822dada059cef9826c0665e2d0bb46d30de59) | MIT | record/observer.ts | Distinguish movement samples from intentional actions. |
| [jacobksamuelson/video-to-html](https://github.com/jacobksamuelson/video-to-html/tree/6c255a189b3aa7b24cb5e7603dacdcb1212e954e) | MIT | timecoded cards | Use a timeline as an index to the original file. |
| [manshoor/video-context](https://github.com/manshoor/video-context/tree/71c64fd66c65a24508d6f5418e0e2cb1d126ec2b) | MIT | FeedbackImportRecovery.swift | Keep references usable when metadata is missing. |
| [wulkano/Kap](https://github.com/wulkano/Kap/tree/c42692fa63ac71ed192e01684beb78a1b864aa88) | MIT | editor/controls/preview.tsx | Keep the playhead separate from the committed range. |

¹ A discovery aid. Check the specific path and revision before considering reuse.
