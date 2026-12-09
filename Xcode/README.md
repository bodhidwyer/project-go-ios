# Xcode build files

XcodeGen writes the iPhone app's Info.plist and entitlements here when it
generates `ProjectGo.xcodeproj` from `project.yml`. They're generated, so Git
ignores them.

The xtool build doesn't use this folder. It reads `Info.plist` and
`ProjectGo.entitlements` at the top of the repo instead.
