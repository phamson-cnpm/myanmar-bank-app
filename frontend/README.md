# App ngân hàng Myanmar (Flutter)

Đăng ký, eKYC thẻ NRC, quét mặt từng bước có server chấm, chuyển tiền, QR, sao kê. Tiếng Anh và tiếng Myanmar.

## Cài lên điện thoại lần đầu

**Chuẩn bị**

- Cài Flutter bản stable mới nhất (cần từ 3.44): https://docs.flutter.dev/get-started
- Cài Android Studio để build Android. Lần mở đầu tiên bấm cài đủ Android SDK, rồi chạy `flutter doctor --android-licenses`.
- Build iPhone thì phải có máy Mac, cài Xcode và CocoaPods.
- Giải nén vào đường dẫn không dấu, không khoảng trắng, ví dụ `D:\myanmar_bank_app\frontend`. Đường dẫn có dấu tiếng Việt hay làm build Android lỗi.
- Windows, dự án ở ổ khác ổ `C:` mà build báo `this and base files have different roots`: thêm dòng `kotlin.incremental=false` vào `android/gradle.properties`, chạy `flutter clean` rồi build lại. `tool/setup.dart` đã tự thêm dòng này.
- `flutter doctor` phải xanh ở mục Android toolchain và, trên Mac, mục Xcode.

**Tạo thư mục ios/ và android/** (chỉ làm một lần, đổi `com.tenban` thành tên của bạn):

```
cd D:\myanmar_bank_app\frontend
dart tool/setup.dart com.tenban
```

Đừng để `com.example`: Apple từ chối mã app đã có người dùng. Muốn đổi mã app sau này thì xóa `ios/` và `android/` rồi chạy lại lệnh trên.

**Android**

1. Trên điện thoại: Cài đặt > Giới thiệu > bấm 7 lần vào Số bản dựng, rồi bật Gỡ lỗi USB trong Tùy chọn nhà phát triển.
2. Cắm cáp, bấm Cho phép trên điện thoại, chạy `flutter devices` để thấy tên máy.
3. `flutter run --release --dart-define=DEMO=true`
4. Muốn có file gửi cho người khác: `flutter build apk --release --dart-define=DEMO=true`, file nằm ở `build/app/outputs/flutter-apk/app-release.apk`.

**iPhone (trên máy Mac)**

1. Cắm iPhone, bấm Tin cậy. Mở `ios/Runner.xcworkspace`, vào Runner > Signing & Capabilities, chọn Team là Apple ID của bạn.
2. Trên iPhone: Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển, bật lên rồi khởi động lại máy.
3. `flutter run --release --dart-define=DEMO=true`
4. Lần đầu mở app bị chặn: Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị, bấm Tin cậy tài khoản của bạn.

Dùng Apple ID miễn phí thì app chạy 7 ngày rồi phải cài lại. Phải có `--release`, vì bản debug trên iPhone không mở được khi đã rút cáp.

**Cập nhật từ bản cũ**

Giải nén đè lên thư mục cũ rồi chạy `flutter pub get`. Bản cũ hơn ngày 22/12 chưa có gói `image_picker`: trên Mac chạy lại `dart tool/setup.dart` để thêm dòng `NSPhotoLibraryUsageDescription`.

**Demo hay server thật**

- `DEMO=true`: server giả nằm trong app, OTP 123456, hồ sơ tự duyệt sau vài giây. Sửa số NRC, tên, ngày sinh hoặc quét mặt không khớp thì chờ khoảng 30 giây, giả làm nhân viên duyệt. Camera vẫn là camera thật.
- Bỏ `--dart-define=DEMO=true`: app gọi `https://ekycmm.metatekvn.com`. Đổi địa chỉ: `--dart-define=API=https://...`

## Build trên GitHub, không cần cài gì

File `.github/workflows/build.yml` để GitHub build cả hai bản trên máy của họ:

1. Tạo repo **riêng tư** trên GitHub, đẩy toàn bộ thư mục này lên. Nếu tải lên bằng trình duyệt, nhớ kiểm tra thư mục `.github` đã lên cùng.
2. Vào tab Actions > Build > Run workflow. Ô `org` điền `com.tenban`.
3. Chạy xong thì tải kết quả ở cuối trang: `android` có 2 file APK (demo và server thật), `ios-chua-ky` có 2 file IPA.

APK cài được ngay. IPA **chưa ký nên chưa cài được lên iPhone**, nó chỉ cho biết bản iPhone build có lỗi không. Mỗi lần build lại, gỡ app cũ trên Android trước khi cài bản mới vì chữ ký khác nhau.

## Chạy test

```
cd packages/bank_core
dart run test/run_tests.dart     # 109 bài về luồng và logic, gồm 40.000 thao tác bấm ngẫu nhiên
dart run test/http_tests.dart    # cả luồng qua HTTP thật tới một server chạy tại chỗ
cd ../..
flutter test                     # vẽ các màn chính ở 3 cỡ máy, 2 ngôn ngữ
```

Chạy nhiều hơn: `SEEDS=3000 dart run test/run_tests.dart` (1,5 triệu thao tác).

## Mã nguồn nằm ở đâu

| Chỗ | Việc |
|---|---|
| `packages/bank_core/lib/src/flow.dart` | Luật chuyển màn, mọi trạng thái, mọi lỗi. Sửa luồng thì sửa ở đây |
| `packages/bank_core/lib/src/api.dart` | Các API app dùng và việc làm mới token |
| `packages/bank_core/lib/src/strings.dart` | Toàn bộ chữ, hai ngôn ngữ |
| `packages/bank_core/lib/src/scan.dart` | Thứ tự các bước quét mặt |
| `packages/bank_core/lib/src/jpeg.dart` | Đổi khung hình camera thành ảnh JPEG, xoay cho đứng |
| `packages/bank_core/lib/io.dart` | Gọi HTTP, thời gian chờ |
| `packages/bank_core/lib/src/mock_server.dart` | Server giả cho bản demo và cho test |
| `lib/parts.dart` | Màu, nút, thẻ cam, bàn phím PIN, biểu đồ |
| `lib/sign_in.dart`, `kyc.dart`, `money.dart`, `profile.dart`, `notices.dart` | Các màn hình |
| `lib/send.dart` | Chuyển tiền: màn chính, màn nhập, khung chat, mẫu chuyển tiền, bảng kiểm tra trước khi nhập PIN |
| `lib/scan.dart` | Vòng sáng quanh khuôn mặt, chữ hướng dẫn và gợi ý |
| `lib/qr.dart` | Quét QR, đọc QR từ ảnh trong máy, mã QR của tôi |
| `packages/bank_core/lib/src/qr.dart` | Vẽ mã QR và quy định nội dung mã |
| `lib/camera.dart` | Mở camera, chụp thẻ, lấy khung hình khi quét mặt |
| `lib/device.dart` | Keychain/Keystore, Face ID, xóa file tạm |

Ảnh khuôn mặt chỉ nằm trong bộ nhớ, không ghi ra file. Ảnh thẻ là file tạm và bị xóa ngay sau khi đọc. App không lưu PIN.

## Chụp thẻ

Bấm nút là chụp một ảnh gốc của camera. Hình trên màn đứng yên ở đúng ảnh đó trong lúc gửi `POST /v1/sessions/{id}/documents` và chờ server đọc. Server nhận thì sang bước sau. Server từ chối thì hiện lý do và camera chạy lại để chụp tiếp. Hướng hình khóa dọc như app, nên nghiêng máy thì ảnh không xoay theo.

## Quét mặt

1. App lấy động tác từ server, rồi cứ khoảng 0,35 giây gửi một khung hình lên `POST /v1/face/step`.
2. Server trả `done: true` thì khách giữ yên thêm 0,8 giây, app lấy ảnh đạt mới nhất trong lúc đó, báo "Good" 0,7 giây rồi mới sang bước sau. Mỗi bước mở đầu bằng 0,8 giây để đọc hướng dẫn. Chưa đúng thì hỏi tiếp; sau 1,5 giây mới hiện gợi ý như "Wrong way" hay "Move closer".
3. Đủ ảnh thì gửi cả bộ: eKYC gửi `/v1/sessions/{id}/face`, chuyển tiền, quên PIN và đổi số gửi `frames` như cũ. Server chấm lại lần cuối.
4. Quá 100 giây thì dừng và mời làm lại. Gặp `bad_step` thì đi lại từ bước nhìn thẳng. Mất mạng vài lần liền mới báo lỗi. Các trường hợp này không mất lượt.

eKYC không còn quay mp4. Trong video, quay nhầm bên một lần là bị `not_verified` và mất lượt; gửi ảnh thì chỉ tính những ảnh đã đúng. SDK `ekyc_sdk` cũng quét bằng ảnh.

Chuyển tiền từ 500.000 MMK dùng màn riêng: khung bầu dục, vào là tự quét, không có nút. App làm đúng danh sách `actions` server gửi. Bản demo gửi danh sách rỗng nên khách chỉ nhìn vào camera. Backend hiện gửi 3 động tác, nên với server thật khách vẫn phải quay mặt cho tới khi backend đổi.

Chỉnh nhịp quét: `pace` trong `lib/main.dart`, ví dụ `ScanPace(hold: Duration(milliseconds: 1200))`. `read` là thời gian đọc, `ask` là nhịp hỏi server, `hold` là thời gian giữ yên, `good` là thời gian hiện "Good". Thời gian chờ gợi ý và giới hạn 100 giây: `hintAfter`, `scanFor` trong `flow.dart`.

## Luồng vào app

1. Số điện thoại, OTP, đặt PIN.
2. Đọc và đồng ý nội dung thu thập dữ liệu, chụp hai mặt thẻ NRC, sửa thông tin, quét mặt, gửi.
3. Gửi xong, app hỏi kết quả 2 giây một lần trong 15 giây (màn "Checking your details"). Backend duyệt ngay thì khách vào thẳng, không thấy màn chờ. Quá 15 giây mới hiện màn chờ nhân viên. Chưa duyệt thì không vào được trang chủ, kể cả khi tắt app mở lại.
4. Duyệt xong mới hỏi bật Face ID rồi vào trang chủ.

Nội dung đồng ý lấy từ `GET /me/consents/ekyc` theo ngôn ngữ đang chọn, không chép vào app. Đã đồng ý bản hiện hành thì app không hỏi lại. Ngân hàng ra bản mới thì khách phải đồng ý lại trước lần eKYC kế tiếp, không cần cập nhật app.

PIN đặt trước giấy tờ vì backend chỉ mở hồ sơ eKYC cho người đã đăng nhập.

Mở lại app: màn đăng nhập có họ tên, số điện thoại che bớt, ô PIN, nút Face ID hoặc vân tay, Quét QR, QR của tôi và Chuyển tiền. Họ tên và số tài khoản được cất trong Keychain/Keystore, đổi sang số khác thì bị xóa. "QR của tôi" mở được khi chưa đăng nhập, các nút còn lại phải đăng nhập xong mới dùng được.

## Những chỗ đang chờ backend

- **Duyệt tự động:** backend hiện để mọi hồ sơ ở `needs_review` cho nhân viên duyệt. Khi backend trả `approved` ngay sau `submit`, app vào thẳng, không phải sửa code.
- **Thông báo:** chưa có API, nên màn thông báo ghép từ 20 giao dịch gần nhất. Khi có API thì sửa `openNotices` trong `flow.dart` và `lib/notices.dart`.
- **Mã QR:** nội dung đang là `demobank://pay?to=<số tài khoản>`, chỉ app này đọc được. Muốn quét qua lại với ngân hàng khác ở Myanmar thì cần chuẩn QR mà ngân hàng của bạn dùng.
- **Tra tên theo số tài khoản:** chưa có API. Người đã lưu hiện tên ngay, người mới thì hiện tên ở bảng kiểm tra trước khi nhập PIN. Khi có API, viết một hàm gọi nó rồi đưa vào `finder` trong `lib/main.dart`, tên sẽ tự hiện lúc gõ.
- **Chuyển theo số điện thoại, số thẻ:** hai nút này chỉ hiện khi có `finder`. Bản demo có, bản nối server thật đang ẩn.
- **Chuyển sang ngân hàng khác:** API chưa có trường ngân hàng, nên bản thật chỉ có Demo Bank. Danh sách ngân hàng trong bản demo nằm ở `demoBanks`.
- **Khung chat từng người** ghép giao dịch theo tên, vì API không trả số tài khoản của bên kia. Hai người đã lưu trùng tên thì app hiện một dòng báo.
- **Mẫu chuyển tiền** lưu trong Keychain/Keystore của máy, tối đa 50 mẫu. Gỡ app, đổi máy hoặc đăng nhập số khác thì mất mẫu.
- **Quét mặt khi chuyển tiền:** nhờ backend cho `POST /transfers/{id}/face-challenge` trả `actions: []`, `frames_required: 1` (chỉ nhìn thẳng), kèm kiểm tra chống ảnh chụp ở phía server. Nếu chưa có kiểm tra đó thì trả `actions: ["move_closer"]`. App không phải sửa.
- **Vòng sáng** chỉ phía cần quay, không bám theo mặt thật. Sang bước sau là do server trả lời.
- **Xóa tài khoản:** backend đã có API (`/me/deletion-request`), app chưa có màn này. Hiện app chỉ báo đúng lỗi khi tài khoản đang chờ xóa.

## Phải thử trên máy thật trước khi giao

1. **Trái, phải không bị lật.** Chạy với server thật, quay đúng bên app yêu cầu. Nếu app cứ báo "Wrong way" dù quay đúng thì ảnh đang bị lật. Plugin camera gốc cho ảnh ngược trên iPhone, nên `packages/camera_avfoundation` là bản đã sửa một dòng (xem `CHANGED.md`). Thử cả iPhone lẫn Android.
2. **Nhịp quét mặt** trên mạng 4G thật: mỗi khung hình khoảng 60 đến 120 KB. Nếu chậm thì tăng `ask` trong `pace`.
3. Khung bầu dục: mặt phải nằm gọn trong khung và đủ lớn. Nếu server hay báo mặt quá nhỏ thì tăng kích thước khung trong `RingPainter`.
4. Ảnh thẻ NRC thật, đủ sáng và thiếu sáng.
5. Quét QR từ màn hình máy khác, cả khi chưa đăng nhập. Tải lên một ảnh chụp màn hình có mã QR, một ảnh không có mã.
6. Tắt mạng giữa lúc xác nhận chuyển tiền: app phải hỏi lại server, không trừ hai lần.
7. Từ chối quyền camera, rồi bật lại trong Cài đặt.
8. Face ID đúng, sai, bấm hủy.
9. Người Myanmar đọc lại chữ trong `strings.dart`.

## Nếu `setup.dart` không chạy được, làm bằng tay

- `flutter create --platforms=ios,android --org com.tenban --project-name myanmar_bank .` rồi xóa `test/widget_test.dart`.
- `ios/Runner/Info.plist`: thêm `NSCameraUsageDescription`, `NSFaceIDUsageDescription`, `NSPhotoLibraryUsageDescription` và `NSMicrophoneUsageDescription`.
- `android/app/src/main/AndroidManifest.xml`: thêm quyền `INTERNET`, `CAMERA`, `USE_BIOMETRIC` và `android:allowBackup="false"`.
- `MainActivity.kt`: đổi `FlutterActivity` thành `FlutterFragmentActivity`.
- `styles.xml` (cả `values` và `values-night`): `LaunchTheme` có parent là `Theme.AppCompat.DayNight`.
