# What differs from camera_avfoundation 0.11.1

One line in `darwin/camera_avfoundation/Sources/camera_avfoundation/DefaultCamera.swift`:
`connection.isVideoMirrored` is `false` for the front camera (it was `true`). In `pubspec.yaml` the
`dev_dependencies` are left out, and the example and the tests are not copied.

Why: the original gives mirrored pictures and video from the front camera of an iPhone. The backend tells left from
right, so a mirrored face scan fails.

When the original offers a way to turn mirroring off, delete this folder and the `dependency_overrides` in the
`pubspec.yaml` of the app, and the `Transform.flip` in `lib/camera.dart`.

The code belongs to the Flutter authors and keeps their license, see `LICENSE`.
