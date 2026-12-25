import 'flow.dart';

/// Key: English, Myanmar. The Myanmar column needs a native reader before release.
const _t = <String, (String, String)>{
  // Messages
  'net': (
    'No connection. Check your internet and try again.',
    'အင်တာနက် မရပါ။ စစ်ဆေးပြီး ထပ်ကြိုးစားပါ။',
  ),
  'signed_out': ('Please sign in again.', 'ကျေးဇူးပြု၍ ပြန်ဝင်ပါ။'),
  'signed_out_all': (
    'You are signed out on all phones.',
    'ဖုန်းအားလုံးမှ ထွက်ပြီးပါပြီ။',
  ),
  'pin_locked': (
    'Too many wrong PINs. Wait before you try again.',
    'PIN အမှားများလွန်းပါသည်။ ခဏစောင့်ပါ။',
  ),
  'face_locked': (
    'Too many failed scans. Wait before you try again.',
    'မျက်နှာစစ်ဆေးမှု အကြိမ်များစွာ မအောင်မြင်ပါ။ ခဏစောင့်ပါ။',
  ),
  'too_fast': (
    'Please wait {s} seconds, then try again.',
    '{s} စက္ကန့် စောင့်ပြီး ထပ်ကြိုးစားပါ။',
  ),
  'wrong_login': (
    'The number or the PIN is wrong.',
    'ဖုန်းနံပါတ် သို့မဟုတ် PIN မှားနေပါသည်။',
  ),
  'wrong_pin': (
    'Wrong PIN. {n|try|tries} left.',
    'PIN မှားနေပါသည်။ {n} ကြိမ် ကျန်ပါသည်။',
  ),
  'insufficient_funds': (
    'Not enough money. You have {n} MMK.',
    'ငွေမလောက်ပါ။ လက်ကျန် {n} ကျပ်။',
  ),
  'daily_limit': (
    'Over your daily limit. You can still send {n} MMK today.',
    'နေ့စဉ်ကန့်သတ်ချက် ကျော်နေပါသည်။ ယနေ့ {n} ကျပ် လွှဲနိုင်ပါသေးသည်။',
  ),
  'busy_service': (
    'The service is busy. Try again in a few seconds.',
    'ဝန်ဆောင်မှု အလုပ်များနေပါသည်။ ခဏနေ ထပ်ကြိုးစားပါ။',
  ),
  'unknown': (
    'Something went wrong. Try again. Reference: {id}',
    'အမှားတစ်ခု ဖြစ်ပါသည်။ ထပ်ကြိုးစားပါ။ ကိုးကား: {id}',
  ),
  'invalid_phone': (
    'Enter a Myanmar mobile number, such as 09 771 234 567.',
    'မြန်မာဖုန်းနံပါတ် ထည့်ပါ။ ဥပမာ 09 771 234 567',
  ),
  'phone_registered': (
    'This number already has an account. Enter your PIN.',
    'ဤနံပါတ်တွင် အကောင့်ရှိပြီးပါပြီ။ PIN ထည့်ပါ။',
  ),
  'phone_not_registered': (
    'This number has no account yet. You can open one now.',
    'ဤနံပါတ်တွင် အကောင့်မရှိသေးပါ။ ယခု ဖွင့်နိုင်ပါသည်။',
  ),
  'recipient_not_found': (
    'No account has this number.',
    'ဤအကောင့်နံပါတ် မရှိပါ။',
  ),
  'same_account': (
    'This is your own account.',
    'ဤသည် သင့်ကိုယ်ပိုင် အကောင့်ဖြစ်ပါသည်။',
  ),
  'recipient_unavailable': (
    'This account cannot receive money now.',
    'ဤအကောင့်သည် ယခု ငွေလက်ခံ၍ မရပါ။',
  ),
  'deletion_requested': (
    'You asked the bank to close this account, so this is not possible now.',
    'အကောင့်ပိတ်ရန် တောင်းဆိုထားသဖြင့် ယခု လုပ်၍မရပါ။',
  ),
  'image_too_large': (
    'The photo is too large. Take it again.',
    'ဓာတ်ပုံ ကြီးလွန်းပါသည်။ ပြန်ရိုက်ပါ။',
  ),
  'image_too_small': (
    'The photo is too small. Take it again.',
    'ဓာတ်ပုံ သေးလွန်းပါသည်။ ပြန်ရိုက်ပါ။',
  ),
  'invalid_image': (
    'The photo cannot be read. Take it again.',
    'ဓာတ်ပုံ ဖတ်မရပါ။ ပြန်ရိုက်ပါ။',
  ),
  'otp_wrong': (
    'Wrong code. {n|try|tries} left.',
    'ကုဒ် မှားနေပါသည်။ {n} ကြိမ် ကျန်ပါသည်။',
  ),
  'otp_expired': (
    'This code no longer works. Ask for a new one.',
    'ဤကုဒ် သုံးမရတော့ပါ။ ကုဒ်အသစ် တောင်းပါ။',
  ),
  'too_late': (
    'That took too long. Start again with your number.',
    'အချိန်ကျော်သွားပါသည်။ ဖုန်းနံပါတ်မှ ပြန်စပါ။',
  ),
  'pin_changed': (
    'Your PIN is changed. Other phones are signed out.',
    'PIN ပြောင်းပြီးပါပြီ။ အခြားဖုန်းများမှ ထွက်ပြီးပါပြီ။',
  ),
  'phone_changed': (
    'Your number is changed. Sign in with it from now on.',
    'ဖုန်းနံပါတ် ပြောင်းပြီးပါပြီ။ ယခုမှစ၍ နံပါတ်အသစ်ဖြင့် ဝင်ပါ။',
  ),
  'bio_failed': (
    'That did not work. Use your PIN.',
    'မအောင်မြင်ပါ။ PIN သုံးပါ။',
  ),
  'bio_none': (
    'Set up Face ID or a fingerprint in your phone settings first.',
    'ဖုန်းဆက်တင်တွင် Face ID သို့မဟုတ် လက်ဗွေ အရင်သတ်မှတ်ပါ။',
  ),
  'challenge_invalid': (
    'Time ran out. Start the scan again.',
    'အချိန်ကုန်သွားပါသည်။ စစ်ဆေးမှု ပြန်စပါ။',
  ),
  'scan_slow': (
    'That took too long. Start the scan again.',
    'အချိန်ကြာလွန်းပါသည်။ စစ်ဆေးမှု ပြန်စပါ။',
  ),
  'consent_new': (
    'The text has changed. Please read it again.',
    'စာသား ပြောင်းလဲသွားပါသည်။ ကျေးဇူးပြု၍ ပြန်ဖတ်ပါ။',
  ),
  'kyc_restart': (
    'The last check has ended. Please start again.',
    'ယခင်စစ်ဆေးမှု ပြီးဆုံးသွားပါပြီ။ ပြန်စပါ။',
  ),
  'steps_missing': ('One step is still missing.', 'အဆင့်တစ်ခု ကျန်နေပါသေးသည်။'),
  'field_empty': (
    'Fill in every line you change.',
    'ပြင်ဆင်သော အကွက်တိုင်းကို ဖြည့်ပါ။',
  ),
  'face_human': (
    'We could not confirm your face. Send your details and our staff will check.',
    'မျက်နှာကို အတည်မပြုနိုင်ပါ။ အချက်အလက် ပို့ပါ၊ ဝန်ထမ်းက စစ်ဆေးပါမည်။',
  ),
  'kyc_ok': (
    'You are verified. Your account is open.',
    'အတည်ပြုပြီးပါပြီ။ သင့်အကောင့် ဖွင့်ပြီးပါပြီ။',
  ),
  'need_account': ('Enter an account number.', 'အကောင့်နံပါတ် ထည့်ပါ။'),
  'need_amount': ('Enter an amount.', 'ငွေပမာဏ ထည့်ပါ။'),
  'note_long': (
    'Keep the note under 140 characters.',
    'မှတ်ချက်ကို စာလုံး ၁၄၀ အတွင်း ရေးပါ။',
  ),
  'transfer_expired': (
    'The 10 minutes are over. Check the details and continue again.',
    '၁၀ မိနစ် ကျော်သွားပါပြီ။ စစ်ဆေးပြီး ပြန်ဆက်ပါ။',
  ),
  'not_sent': (
    'The money was not sent. You can try again.',
    'ငွေ မလွှဲရသေးပါ။ ထပ်ကြိုးစားနိုင်ပါသည်။',
  ),
  'unsure': (
    'We do not know yet if the money was sent. Check before you do anything else.',
    'ငွေလွှဲပြီး မပြီး မသိရသေးပါ။ အရင် စစ်ဆေးပါ။',
  ),
  'not_saved': (
    'The money was sent, but the person was not saved.',
    'ငွေလွှဲပြီးပါပြီ၊ သို့သော် လက်ခံသူကို မသိမ်းနိုင်ပါ။',
  ),
  'saved': ('{name} is saved.', '{name} ကို သိမ်းပြီးပါပြီ။'),
  // Photo problems
  'p_blurry': (
    'The photo is blurry. Hold the phone still and take it again.',
    'ဓာတ်ပုံ ဝါးနေပါသည်။ ဖုန်းကို ငြိမ်ငြိမ်ကိုင်ပြီး ပြန်ရိုက်ပါ။',
  ),
  'p_glare': (
    'Light shines on the card. Tilt it or move away from the lamp.',
    'ကတ်ပေါ်တွင် အလင်းပြန်နေပါသည်။ ထောင့်ပြောင်းပါ။',
  ),
  'p_not_a_card': (
    'We cannot see an NRC card. Fit the card in the frame.',
    'မှတ်ပုံတင်ကတ် မတွေ့ပါ။ ကတ်ကို ဘောင်အတွင်း ထားပါ။',
  ),
  'p_wrong_side': (
    'That is the other side. Turn the card over.',
    'ကတ်၏ မျက်နှာဘက် မှားနေပါသည်။ လှန်ပါ။',
  ),
  'p_cut_off': (
    'Part of the card is missing. Move the phone back a little.',
    'ကတ်၏ တစ်စိတ်တစ်ပိုင်း မပါပါ။ ဖုန်းကို အနည်းငယ် ခွာပါ။',
  ),
  'p_no_portrait': (
    'The photo on the card is not clear. Move closer, in good light.',
    'ကတ်ပေါ်ရှိ ဓာတ်ပုံ မကြည်လင်ပါ။ အလင်းကောင်းသောနေရာတွင် နီးကပ်ပါ။',
  ),
  'p_no_face': (
    'We cannot see your face. Move into the light.',
    'မျက်နှာ မတွေ့ပါ။ အလင်းရှိရာသို့ ရွှေ့ပါ။',
  ),
  'p_multiple_faces': (
    'There is more than one face. Scan alone.',
    'မျက်နှာ တစ်ခုထက်ပိုနေပါသည်။ တစ်ယောက်တည်း စစ်ဆေးပါ။',
  ),
  'p_face_too_small': (
    'Your face is too far away. Move closer.',
    'မျက်နှာ ဝေးလွန်းပါသည်။ နီးကပ်ပါ။',
  ),
  'p_not_facing_camera': (
    'Look straight at the camera first.',
    'ကင်မရာကို တည့်တည့် အရင်ကြည့်ပါ။',
  ),
  'p_bad_light': (
    'Your face is too dark or too bright. Go to an evenly lit place.',
    'မျက်နှာ မှောင်လွန်း သို့မဟုတ် လင်းလွန်းပါသည်။ အလင်းညီသော နေရာသို့ သွားပါ။',
  ),
  // The server does not say whether the face was another one or did not look real, so the advice has to fit both.
  'p_not_verified': (
    'We could not confirm it is you. Use your own card, face the light and keep your whole face in the frame. {n|try|tries} left.',
    'သင်ဖြစ်ကြောင်း အတည်မပြုနိုင်ပါ။ ကိုယ်ပိုင်ကတ်ကို သုံးပါ။ အလင်းဘက်သို့ မျက်နှာမူပြီး မျက်နှာတစ်ခုလုံးကို ဘောင်အတွင်း ထားပါ။ {n} ကြိမ် ကျန်ပါသည်။',
  ),
  // For a transfer, a new PIN or a new number: there is no card in it
  'p_not_owner': (
    'We could not confirm it is you. Only the account owner can do this. Face the light and keep your whole face in the frame. {n|try|tries} left.',
    'သင်ဖြစ်ကြောင်း အတည်မပြုနိုင်ပါ။ အကောင့်ပိုင်ရှင်သာ လုပ်ဆောင်နိုင်ပါသည်။ အလင်းဘက်သို့ မျက်နှာမူပြီး မျက်နှာတစ်ခုလုံးကို ဘောင်အတွင်း ထားပါ။ {n} ကြိမ် ကျန်ပါသည်။',
  ),
  // Common
  'app': ('Demo Bank', 'Demo Bank'),
  'continue': ('Continue', 'ဆက်လုပ်မည်'),
  'back': ('Back', 'နောက်သို့'),
  'cancel': ('Cancel', 'မလုပ်တော့ပါ'),
  'mmk': ('MMK', 'ကျပ်'),
  'wait_left': ('Try again in {t}', '{t} အကြာတွင် ထပ်ကြိုးစားပါ'),
  // Sign up, sign in
  'welcome_t': ('Your bank, opened from home', 'အိမ်မှ ဖွင့်နိုင်သော သင့်ဘဏ်'),
  'welcome_b': (
    'You need your phone and your NRC card. It takes about 5 minutes.',
    'ဖုန်းနှင့် မှတ်ပုံတင်ကတ် လိုပါသည်။ ၅ မိနစ်ခန့် ကြာပါမည်။',
  ),
  'open_account': ('Open an account', 'အကောင့်ဖွင့်မည်'),
  'have_account': ('I have an account', 'အကောင့် ရှိပါသည်'),
  'phone_t': ('Your phone number', 'သင့်ဖုန်းနံပါတ်'),
  'phone_b': (
    'We will send a 6-digit code to this number.',
    'ဤနံပါတ်သို့ ဂဏန်း ၆ လုံးကုဒ် ပို့ပါမည်။',
  ),
  'phone_l': ('Mobile number', 'ဖုန်းနံပါတ်'),
  'send_code': ('Send code', 'ကုဒ်ပို့ပါ'),
  'otp_t': ('Enter the code', 'ကုဒ်ထည့်ပါ'),
  'otp_b': ('Sent to {phone}', '{phone} သို့ ပို့ပြီးပါပြီ'),
  'otp_demo': (
    'Demo message: your code is {code}',
    'စမ်းသပ်စာ: သင့်ကုဒ်မှာ {code}',
  ),
  'resend': ('Send a new code', 'ကုဒ်အသစ် ပို့ပါ'),
  'resend_in': ('New code in {s} s', '{s} စက္ကန့်အကြာ ကုဒ်အသစ်'),
  'newpin_t': ('Choose a 6-digit PIN', 'ဂဏန်း ၆ လုံး PIN ရွေးပါ'),
  'newpin_b': (
    'You use it to sign in and to send money.',
    'ဝင်ရန်နှင့် ငွေလွှဲရန် သုံးပါမည်။',
  ),
  'newpin_again': ('Enter the PIN again', 'PIN ထပ်ထည့်ပါ'),
  'pin_differs': (
    'The two PINs are different. Choose again.',
    'PIN နှစ်ခု မတူပါ။ ပြန်ရွေးပါ။',
  ),
  'login_t': ('Welcome back', 'ပြန်လည်ကြိုဆိုပါသည်'),
  'hello_u': ('Hello', 'မင်္ဂလာပါ'),
  'scan_qr': ('Scan QR', 'QR ဖတ်မည်'),
  'my_qr': ('My QR', 'ကျွန်ုပ်၏ QR'),
  'qr_b': (
    'Hold the camera over a Demo Bank code',
    'Demo Bank ကုဒ်ပေါ်သို့ ကင်မရာ ချိန်ပါ',
  ),
  'my_qr_b': ('Show this code to receive money', 'ငွေလက်ခံရန် ဤကုဒ်ကို ပြပါ'),
  'qr_none': (
    'Sign in once on this phone to see your code here.',
    'သင့်ကုဒ်ကို မြင်ရရန် ဤဖုန်းတွင် တစ်ကြိမ် ဝင်ပါ။',
  ),
  'qr_demo': (
    'Demo: read the code of 1000000001',
    'စမ်းသပ်ရန် - 1000000001 ၏ ကုဒ်ကို ဖတ်မည်',
  ),
  'qr_unknown': (
    'This is not a Demo Bank code.',
    'ဤကုဒ်သည် Demo Bank ကုဒ် မဟုတ်ပါ။',
  ),
  'qr_sign_in': (
    'Code read. Sign in to go on.',
    'ကုဒ် ဖတ်ပြီးပါပြီ။ ဆက်ရန် အကောင့်ထဲ ဝင်ပါ။',
  ),
  'next_sign_in': ('Sign in to go on.', 'ဆက်ရန် အကောင့်ထဲ ဝင်ပါ။'),
  'bio_first': (
    'Enter your PIN this time. Face ID or your fingerprint works again after that.',
    'ယခုတစ်ကြိမ် PIN ထည့်ပါ။ ထို့နောက် Face ID သို့မဟုတ် လက်ဗွေ ပြန်သုံးနိုင်ပါသည်။',
  ),
  'bio_off': (
    'Sign in with your PIN, then turn this on in your profile.',
    'PIN ဖြင့် ဝင်ပြီး ကိုယ်ရေးစာမျက်နှာတွင် ဖွင့်ပါ။',
  ),
  'login_b': ('Enter your PIN', 'PIN ထည့်ပါ'),
  'forgot': ('Forgot PIN?', 'PIN မေ့နေပါသလား'),
  'other_number': ('Use another number', 'အခြားနံပါတ် သုံးမည်'),
  'unlock_bio': (
    'Unlock with Face ID or fingerprint',
    'Face ID သို့မဟုတ် လက်ဗွေဖြင့် ဖွင့်မည်',
  ),
  'unlock_reason': ('Unlock the app', 'အက်ပ်ကို ဖွင့်ရန်'),
  'enable_reason': ('Turn on quick unlock', 'အမြန်ဖွင့်ခြင်းကို ဖွင့်ရန်'),
  'bio_t': (
    'Open the app with your face or finger?',
    'မျက်နှာ သို့မဟုတ် လက်ဗွေဖြင့် ဖွင့်မလား',
  ),
  'bio_b': (
    'It only opens the app. Sending money still needs your PIN.',
    'အက်ပ်ဖွင့်ရန်သာ ဖြစ်ပါသည်။ ငွေလွှဲရန် PIN လိုပါသည်။',
  ),
  'bio_yes': ('Turn it on', 'ဖွင့်မည်'),
  'bio_no': ('Not now', 'ယခု မလုပ်သေးပါ'),
  'blocked_t': ('This account is blocked', 'ဤအကောင့် ပိတ်ထားပါသည်'),
  'blocked_b': ('Please contact the bank.', 'ဘဏ်သို့ ဆက်သွယ်ပါ။'),
  // Home
  'hello': ('Hello, {name}', 'မင်္ဂလာပါ {name}'),
  'verified': ('Verified', 'အတည်ပြုပြီး'),
  'not_verified': ('Not verified', 'အတည်မပြုရသေး'),
  'balance': ('Money you can use', 'သုံးနိုင်သော ငွေ'),
  'show': ('Show', 'ပြပါ'),
  'hide': ('Hide', 'ဖျောက်ပါ'),
  'daily': ('Daily limit', 'နေ့စဉ်ကန့်သတ်'),
  'face_from': ('Face scan from', 'မျက်နှာစစ် စတင်'),
  'q_transfer': ('Transfer', 'ငွေလွှဲ'),
  'q_people': ('Saved people', 'သိမ်းထားသူများ'),
  'q_statement': ('Statement', 'ငွေစာရင်း'),
  'q_pin': ('Change PIN', 'PIN ပြောင်း'),
  'q_profile': ('My details', 'ကိုယ်ရေး'),
  'week_t': ('Money out this week', 'ဤအပတ် ထွက်ငွေ'),
  'spent': ('Sent in 7 days', '၇ ရက်အတွင်း လွှဲငွေ'),
  'recent_t': ('Recent transactions', 'လတ်တလော စာရင်း'),
  'see_all': ('See all', 'အားလုံးကြည့်'),
  'nothing': ('Nothing here yet', 'ဘာမှ မရှိသေးပါ'),
  'gate_t': (
    'Two checks, then your account is open',
    'အကောင့်ဖွင့်ရန် နှစ်ဆင့်သာ',
  ),
  'gate_b': (
    'Banks must know their customers. You can use the app once your card and face are approved.',
    'ဘဏ်များသည် ဖောက်သည်ကို စစ်ဆေးရပါသည်။ ကတ်နှင့် မျက်နှာ အတည်ပြုပြီးမှ အက်ပ်ကို သုံးနိုင်ပါသည်။',
  ),
  'k_inProgress': ('Your check is not finished', 'စစ်ဆေးမှု မပြီးသေးပါ'),
  'k_inProgress_b': (
    'Go on from where you stopped.',
    'ရပ်ခဲ့သောနေရာမှ ဆက်လုပ်ပါ။',
  ),
  'k_inProgress_a': ('Go on', 'ဆက်လုပ်မည်'),
  'k_rejected_a': ('Do it again', 'ပြန်လုပ်မည်'),
  'nav_home': ('Home', 'ပင်မ'),
  'nav_statement': ('Statement', 'စာရင်း'),
  'nav_people': ('People', 'လူများ'),
  'nav_profile': ('Profile', 'ကိုယ်ရေး'),
  // eKYC
  'consent_t': ('Before you start', 'မစတင်မီ'),
  'consent_1': ('Have your NRC card ready', 'မှတ်ပုံတင်ကတ် အဆင်သင့်ထားပါ'),
  'consent_2': (
    'Find a bright place, without other people',
    'အလင်းကောင်းပြီး တစ်ယောက်တည်းရှိသော နေရာရှာပါ',
  ),
  'consent_3': ('Finish within 30 minutes', '၃၀ မိနစ်အတွင်း ပြီးအောင်လုပ်ပါ'),
  'consent_ok': (
    'I have read this and I agree.',
    'ဖတ်ရှုပြီးပါပြီ၊ သဘောတူပါသည်။',
  ),
  'consent_load': ('Loading the text', 'စာသားကို ယူနေပါသည်'),
  'consent_none': (
    'The text did not load, so the check cannot start yet.',
    'စာသား မရသေးပါ။ ထို့ကြောင့် စစ်ဆေးမှု မစနိုင်သေးပါ။',
  ),
  'step': ('Step {n} of 4', 'အဆင့် {n} / 4'),
  'front_t': ('Front of your NRC card', 'မှတ်ပုံတင်ကတ် ရှေ့ဘက်'),
  'back_t': ('Back of your NRC card', 'မှတ်ပုံတင်ကတ် နောက်ဘက်'),
  'card_b': (
    'Fill the frame with the card. All four corners must show.',
    'ကတ်ကို ဘောင်အပြည့်ထားပါ။ ထောင့်လေးထောင့် မြင်ရပါမည်။',
  ),
  'take_photo': ('Take photo', 'ဓာတ်ပုံရိုက်မည်'),
  'reading': ('Reading your card', 'ကတ်ကို ဖတ်နေပါသည်'),
  'review_t': ('Check your details', 'အချက်အလက် စစ်ဆေးပါ'),
  'review_b': (
    'Compare with your card. Marked lines may be wrong.',
    'ကတ်နှင့် တိုက်ကြည့်ပါ။ အမှတ်အသားပါသောလိုင်း မှားနိုင်ပါသည်။',
  ),
  'please_check': ('Please check', 'စစ်ဆေးပါ'),
  'retake_front': ('Retake front', 'ရှေ့ဘက် ပြန်ရိုက်'),
  'retake_back': ('Retake back', 'နောက်ဘက် ပြန်ရိုက်'),
  'retake_card': ('Take the card photos again', 'ကတ်ဓာတ်ပုံများ ပြန်ရိုက်မည်'),
  'all_correct': ('These are correct', 'အားလုံး မှန်ပါသည်'),
  'face_t': ('Scan your face', 'မျက်နှာကို စစ်ဆေးပါ'),
  'face_pay_t': ('Confirm it is you', 'သင်ဖြစ်ကြောင်း အတည်ပြုပါ'),
  'tips_t': ('Before you start', 'မစတင်မီ'),
  'tip_light': ('Bright place', 'အလင်းကောင်းပါစေ'),
  'tip_eye': ('Phone at eye level', 'မျက်လုံးအမြင့်တွင် ကိုင်ပါ'),
  'tip_bare': (
    'No glasses, mask or hat',
    'မျက်မှန် နှာခေါင်းစည်း ဦးထုပ် ချွတ်ပါ',
  ),
  'face_go': ('I am ready', 'အဆင်သင့်ပါ'),
  'in_frame': (
    'Put your face inside the frame',
    'မျက်နှာကို ဘောင်အတွင်း ထားပါ',
  ),
  'hold_still': ('Hold the phone still', 'ဖုန်းကို ငြိမ်ငြိမ် ကိုင်ပါ'),
  'checking_face': ('Checking your face', 'မျက်နှာကို စစ်ဆေးနေပါသည်'),
  'straight': ('Look straight', 'တည့်တည့်ကြည့်ပါ'),
  'turn_left': ('Turn to your left', 'ဘယ်ဘက်သို့ လှည့်ပါ'),
  'turn_right': ('Turn to your right', 'ညာဘက်သို့ လှည့်ပါ'),
  'move_closer': ('Move closer', 'နီးကပ်ပါ'),
  'ready_t': ('Everything is ready', 'အားလုံး အဆင်သင့်ဖြစ်ပါပြီ'),
  'ready_b': (
    'Send your details to the bank. You cannot change them after that.',
    'အချက်အလက်ကို ဘဏ်သို့ ပို့ပါ။ ပို့ပြီးပါက ပြင်၍မရပါ။',
  ),
  'send_details': ('Send my details', 'အချက်အလက် ပို့မည်'),
  'done_card': ('NRC card, both sides', 'မှတ်ပုံတင်ကတ် နှစ်ဖက်'),
  'done_details': ('Details checked', 'အချက်အလက် စစ်ပြီး'),
  'done_face': ('Face scanned', 'မျက်နှာ စစ်ပြီး'),
  'check_t': ('Checking your details', 'သင့်အချက်အလက်ကို စစ်ဆေးနေပါသည်'),
  'check_b': (
    'This takes a few seconds. Please keep the app open.',
    'စက္ကန့်အနည်းငယ် ကြာပါမည်။ အက်ပ်ကို ဖွင့်ထားပါ။',
  ),
  'waiting_t': ('We need a little more time', 'အချိန် အနည်းငယ် ထပ်လိုပါသည်'),
  'waiting_b': (
    'Our staff are checking your details. Your account opens as soon as they are done. You can close the app and come back later.',
    'ဝန်ထမ်းများက စစ်ဆေးနေပါသည်။ ပြီးသည်နှင့် သင့်အကောင့် ပွင့်ပါမည်။ အက်ပ်ကို ပိတ်ပြီး နောက်မှ ပြန်လာနိုင်ပါသည်။',
  ),
  'to_home': ('Back to home', 'ပင်မသို့'),
  'check_status': ('Check again', 'ပြန်စစ်မည်'),
  'rejected_t': (
    'We could not accept your details',
    'အချက်အလက်ကို လက်မခံနိုင်ပါ',
  ),
  'r_missing': ('Missing: {f}', 'မပါရှိ: {f}'),
  'r_edited': ('You changed: {f}', 'ပြင်ထားသည်: {f}'),
  'r_low_confidence': (
    'Not clear on the photo: {f}',
    'ဓာတ်ပုံတွင် မကြည်လင်: {f}',
  ),
  'r_verification': (
    'Another check did not pass',
    'အခြားစစ်ဆေးမှု မအောင်မြင်ပါ',
  ),
  // Card fields
  'nrc_no': ('NRC number', 'မှတ်ပုံတင်အမှတ်'),
  'issue_date': ('Date of issue', 'ထုတ်ပေးသည့်ရက်'),
  'name': ('Name', 'အမည်'),
  'father_name': ("Father's name", 'အဘအမည်'),
  'dob': ('Date of birth', 'မွေးသက္ကရာဇ်'),
  'ethnicity_religion': ('Ethnicity, religion', 'လူမျိုး၊ ဘာသာ'),
  'height': ('Height', 'အရပ်'),
  'blood_type': ('Blood type', 'သွေးအုပ်စု'),
  'birthmark': ('Distinguishing mark', 'ထင်ရှားသော အမှတ်အသား'),
  'sr_no': ('Serial number', 'အမှတ်စဉ်'),
  'occupation': ('Occupation', 'အလုပ်အကိုင်'),
  'domicile': ('Address', 'နေရပ်လိပ်စာ'),
  // Transfer home, form, chat, templates
  'send_t': ('Send money', 'ငွေလွှဲမည်'),
  'find_ph': ('Name, number or a message', 'အမည်၊ နံပါတ် သို့မဟုတ် စာ'),
  'paste': ('Paste', 'ကူးထည့်'),
  'paste_none': (
    'There is nothing to paste. Copy a message or a number first.',
    'ကူးထည့်စရာ မရှိပါ။ စာ သို့မဟုတ် နံပါတ်ကို အရင်ကူးပါ။',
  ),
  'paste_hit': ('Found in your message', 'သင့်စာတွင် တွေ့ရှိသည်'),
  'new_account': ('New account', 'အကောင့်အသစ်'),
  'by_account': ('Account number', 'အကောင့် နံပါတ်'),
  'by_phone': ('Phone number', 'ဖုန်း နံပါတ်'),
  'by_card': ('Card number', 'ကတ် နံပါတ်'),
  'templates': ('Transfer templates', 'ငွေလွှဲ ပုံစံများ'),
  'choose_t': ('Choose a person', 'လူရွေးပါ'),
  'sent_n': ('You sent {n}', '{n} လွှဲခဲ့သည်'),
  'got_n': ('You received {n}', '{n} ရခဲ့သည်'),
  'today': ('Today', 'ယနေ့'),
  'nobody': (
    'Nobody with that name. Press New transfer to type a number.',
    'ဤအမည်ဖြင့် မရှိပါ။ နံပါတ်ထည့်ရန် ငွေလွှဲအသစ်ကို နှိပ်ပါ။',
  ),
  'no_people': (
    'Nobody is saved yet. Press New transfer to begin.',
    'သိမ်းထားသူ မရှိသေးပါ။ စတင်ရန် ငွေလွှဲအသစ်ကို နှိပ်ပါ။',
  ),
  'send_to': ('Send to {name}', '{name} ထံ လွှဲမည်'),
  'new_transfer': ('New transfer', 'ငွေလွှဲအသစ်'),
  'chat_with': (
    'Open the chat with {name}',
    '{name} နှင့် စာမျက်နှာကို ဖွင့်မည်',
  ),
  'form_account': ('To an account', 'အကောင့်သို့'),
  'form_phone': ('To a phone number', 'ဖုန်းနံပါတ်သို့'),
  'form_card': ('To a card', 'ကတ်သို့'),
  'full_form': ('Open the full form', 'ပုံစံအပြည့် ဖွင့်မည်'),
  'clear': ('Clear', 'ဖျက်မည်'),
  'bank_l': ('Bank', 'ဘဏ်'),
  'bank_t': ('Choose a bank', 'ဘဏ်ရွေးပါ'),
  'num_ph': ('Type or paste the number', 'နံပါတ် ထည့်ပါ'),
  'card_ph': ('16 digits on the card', 'ကတ်ပေါ်ရှိ ဂဏန်း ၁၆ လုံး'),
  'holder_l': ('Account holder', 'အကောင့်ပိုင်ရှင်'),
  'look_idle': ('The name shows here by itself', 'အမည်ကို ဤနေရာတွင် ပြပါမည်'),
  'look_later_idle': (
    'You see the name before you enter your PIN',
    'PIN မထည့်မီ အမည်ကို မြင်ရပါမည်',
  ),
  'look_busy': ('Looking up the name', 'အမည်ကို ရှာနေပါသည်'),
  'look_later': (
    'You see the name on the next step',
    'နောက်အဆင့်တွင် အမည်ကို မြင်ရပါမည်',
  ),
  'look_no_account': ('No account has this number', 'ဤအကောင့်နံပါတ် မရှိပါ'),
  'look_no_phone': (
    'No account with this phone number',
    'ဤဖုန်းနံပါတ်ဖြင့် အကောင့် မရှိပါ',
  ),
  'look_no_card': ('No card has this number', 'ဤကတ်နံပါတ် မရှိပါ'),
  'look_own': (
    'This is your own account',
    'ဤသည် သင့်ကိုယ်ပိုင် အကောင့်ဖြစ်သည်',
  ),
  'look_failed': (
    'The name did not come. Press to try again',
    'အမည် မရပါ။ ထပ်ကြိုးစားရန် နှိပ်ပါ',
  ),
  'words_ph': ('The amount in words shows here', 'ငွေပမာဏကို စာဖြင့် ပြပါမည်'),
  'you_have': ('You have {n} MMK', 'သင့်တွင် {n} ကျပ် ရှိသည်'),
  'note_s': ('What is it for?', 'ဘာအတွက်လဲ'),
  'as_template': ('Save as a template', 'ပုံစံအဖြစ် သိမ်းမည်'),
  'rule_account': (
    'Enter the account number first',
    'အကောင့်နံပါတ်ကို အရင်ထည့်ပါ',
  ),
  'rule_phone': ('Enter the phone number first', 'ဖုန်းနံပါတ်ကို အရင်ထည့်ပါ'),
  'rule_card': ('Enter the card number first', 'ကတ်နံပါတ်ကို အရင်ထည့်ပါ'),
  'rule_check': ('Check the number above', 'အပေါ်ရှိ နံပါတ်ကို စစ်ပါ'),
  'rule_amount': ('Enter the amount', 'ငွေပမာဏ ထည့်ပါ'),
  'rule_over': ('This is more than you have', 'သင့်လက်ကျန်ထက် များနေပါသည်'),
  'rule_face': (
    'This amount needs your PIN and a face check',
    'PIN နှင့် မျက်နှာစစ်ရန် လိုပါသည်',
  ),
  'rule_pin': ('This amount needs your PIN', 'PIN လိုပါသည်'),
  'short_over': ('More than you have', 'လက်ကျန် မလောက်ပါ'),
  'short_face': ('PIN and face check', 'PIN နှင့် မျက်နှာစစ်'),
  'short_pin': ('PIN', 'PIN'),
  'to_who': ('To', 'သို့'),
  'account_s': ('Account', 'အကောင့်'),
  'go_pin': ('Go on to PIN', 'PIN ထည့်ရန် ဆက်မည်'),
  'go_face': ('Go on to PIN and face check', 'PIN နှင့် မျက်နှာစစ်ရန် ဆက်မည်'),
  'go_back': ('Go back', 'ပြန်သွားမည်'),
  'chat_none': (
    'No transfers with this person yet.',
    'ဤသူနှင့် ငွေလွှဲမှု မရှိသေးပါ။',
  ),
  'chat_mixed': (
    'Two saved people have this name, so the transfers of both show here.',
    'ဤအမည်ဖြင့် နှစ်ဦး သိမ်းထားသဖြင့် နှစ်ဦးလုံး၏ ငွေလွှဲမှုများကို ပြထားသည်။',
  ),
  'send_now': ('Send', 'လွှဲမည်'),
  'tpl_b': (
    'Press one and everything is filled in. You only check it and enter your PIN.',
    'တစ်ခုကို နှိပ်ပါက အားလုံး ဖြည့်ပြီးသား ဖြစ်ပါမည်။ စစ်ပြီး PIN ထည့်ရုံသာ ဖြစ်သည်။',
  ),
  'tpl_none': (
    'No templates yet. Fill in a transfer and turn on "Save as a template".',
    'ပုံစံ မရှိသေးပါ။ ငွေလွှဲစဉ် "ပုံစံအဖြစ် သိမ်းမည်" ကို ဖွင့်ပါ။',
  ),
  'tpl_new': ('New template', 'ပုံစံအသစ်'),
  // QR from a photo
  'upload_qr': ('Upload photo', 'ဓာတ်ပုံတင်'),
  'photo_t': ('QR from a photo', 'ဓာတ်ပုံမှ QR'),
  'photo_ok': ('Code found: {name}', 'ကုဒ်တွေ့ပါပြီ - {name}'),
  'photo_none': (
    'No Demo Bank code in this photo',
    'ဤဓာတ်ပုံတွင် Demo Bank ကုဒ် မရှိပါ',
  ),
  'photo_none_b': (
    'Choose a photo where the whole code shows',
    'ကုဒ်အပြည့် မြင်ရသော ဓာတ်ပုံ ရွေးပါ',
  ),
  'photo_again': ('Choose another photo', 'အခြားဓာတ်ပုံ ရွေးမည်'),
  // Face scan
  'stay_oval': (
    'Keep your face inside the oval',
    'မျက်နှာကို ဘောင်အတွင်း ထားပါ',
  ),
  // The scan of a large transfer: mostly only one step
  'pay_look': ('Look at the camera', 'ကင်မရာကို ကြည့်ပါ'),
  'turn_slow': ('Turn your head slowly', 'ခေါင်းကို ဖြည်းဖြည်း လှည့်ပါ'),
  'fill_oval': ('Until your face fills the oval', 'မျက်နှာ ဘောင်ပြည့်သည်အထိ'),
  'scan_step': ('Step {n} of {m}', 'အဆင့် {n} / {m}'),
  'one_moment': ('One moment, please', 'ခဏစောင့်ပါ'),
  'stay_so': ('Hold still', 'ငြိမ်ငြိမ်နေပါ'),
  'step_ok': ('Good', 'ကောင်းပါသည်'),
  // Hints while the person moves: short, as they are read in a moment
  'h_wrong_way': (
    'Wrong way. Turn to the other side',
    'ဘက်မှားနေသည်။ အခြားဘက်သို့ လှည့်ပါ',
  ),
  'h_too_close': (
    'Too close. Move the phone back a little',
    'နီးလွန်းသည်။ ဖုန်းကို အနည်းငယ် ခွာပါ',
  ),
  'h_not_facing_camera': (
    'Look straight at the camera',
    'ကင်မရာကို တည့်တည့်ကြည့်ပါ',
  ),
  'h_no_face': ('We cannot see your face', 'သင့်မျက်နှာကို မမြင်ရပါ'),
  'h_multiple_faces': ('Only one person, please', 'တစ်ယောက်တည်းသာ ရှိပါစေ'),
  'h_face_too_small': ('Too far. Move closer', 'ဝေးလွန်းသည်။ နီးကပ်ပါ'),
  'h_bad_light': (
    'Too dark or too bright. Find even light',
    'မှောင်လွန်း သို့မဟုတ် လင်းလွန်းသည်။ အလင်းညီသောနေရာ ရှာပါ',
  ),
  // Transfers
  'to_l': ('Account number', 'အကောင့်နံပါတ်'),
  'add_new': ('Add new', 'အသစ်ထည့်'),
  'from_l': ('From', 'မှ'),
  'note_l': ('Note', 'မှတ်ချက်'),
  'amount_l': ('Amount', 'ငွေပမာဏ'),
  'confirm_t': ('Check your transfer', 'ငွေလွှဲမှု စစ်ဆေးပါ'),
  'send_again': ('Send again', 'ပြန်ပို့မည်'),
  'cam_denied': (
    'Allow the camera for this app in your phone settings, then come back.',
    'ဖုန်း Settings တွင် ကင်မရာ ခွင့်ပြုပြီး ပြန်လာပါ။',
  ),
  'cam_error': (
    'The camera did not start. Close other apps that use it and try again.',
    'ကင်မရာ မဖွင့်နိုင်ပါ။ ကင်မရာသုံးနေသော အက်ပ်များ ပိတ်ပြီး ထပ်ကြိုးစားပါ။',
  ),
  'try_again': ('Try again', 'ထပ်ကြိုးစားမည်'),
  'notices': ('Notifications', 'အသိပေးချက်များ'),
  'n_in': ('You received {n} MMK', '{n} ကျပ် လက်ခံရရှိပါသည်'),
  'n_out': ('You sent {n} MMK', '{n} ကျပ် လွှဲပြီးပါပြီ'),
  'n_new': ('{n} new', 'အသစ် {n} ခု'),
  'nrc_ok': ('NRC checked', 'မှတ်ပုံတင် စစ်ပြီး'),
  'face_ok': ('Face checked', 'မျက်နှာ စစ်ပြီး'),
  'details_s': (
    'NRC number, date of birth, address',
    'မှတ်ပုံတင်အမှတ်၊ မွေးသက္ကရာဇ်၊ လိပ်စာ',
  ),
  'limits': ('Transfer limits', 'ငွေလွှဲ ကန့်သတ်ချက်'),
  'limits_s': (
    '{a} MMK a day. Face scan from {b} MMK.',
    'တစ်နေ့ {a} ကျပ်။ {b} ကျပ်မှစ၍ မျက်နှာစစ်ပါမည်။',
  ),
  'all_s': ('Use this if you lost a phone', 'ဖုန်းပျောက်ပါက သုံးပါ'),
  'lang_t': ('Choose a language', 'ဘာသာစကား ရွေးပါ'),
  'sent_to': ('Sent to', 'လက်ခံသူ'),
  'sending_to': ('You are sending to', 'လက်ခံမည့်သူ'),
  'after': ('Balance after', 'လွှဲပြီး လက်ကျန်'),
  'save_person': ('Save this person', 'ဤသူကို သိမ်းမည်'),
  'nick_l': ('Name to remember', 'မှတ်မိရန် အမည်'),
  'within': ('Confirm within {t}', '{t} အတွင်း အတည်ပြုပါ'),
  'check_now': ('Check the transfer', 'ငွေလွှဲမှုကို စစ်မည်'),
  'pin_t': ('Enter your PIN', 'PIN ထည့်ပါ'),
  'pin_b': ('To send {n} MMK', '{n} ကျပ် လွှဲရန်'),
  'done_t': ('Money sent', 'ငွေလွှဲပြီးပါပြီ'),
  'again': ('Send another', 'နောက်ထပ် လွှဲမည်'),
  'time_l': ('Time', 'အချိန်'),
  'code_l': ('Reference', 'ကိုးကားအမှတ်'),
  // People, statement
  'people_t': ('Saved people', 'သိမ်းထားသူများ'),
  'save_btn': ('Save', 'သိမ်းမည်'),
  'remove': ('Remove', 'ဖယ်ရှားမည်'),
  'statement_t': ('Statement', 'ငွေစာရင်း'),
  'thisMonth': ('This month', 'ဤလ'),
  'lastMonth': ('Last month', 'ပြီးခဲ့သောလ'),
  'all': ('All', 'အားလုံး'),
  'in': ('Money in', 'ဝင်ငွေ'),
  'out': ('Money out', 'ထွက်ငွေ'),
  // Profile
  'profile_t': ('My details', 'ကိုယ်ရေးအချက်အလက်'),
  'phone_f': ('Phone number', 'ဖုန်းနံပါတ်'),
  'no_data': ('Not available', 'မရှိပါ'),
  'wrong_info': (
    'Something wrong? Contact the bank.',
    'အချက်အလက် မှားနေပါသလား။ ဘဏ်ကို ဆက်သွယ်ပါ။',
  ),
  'language': ('Language', 'ဘာသာစကား'),
  'bio_l': ('Face ID or fingerprint', 'Face ID သို့မဟုတ် လက်ဗွေ'),
  'logout': ('Sign out', 'ထွက်မည်'),
  'logout_all': ('Sign out on all phones', 'ဖုန်းအားလုံးမှ ထွက်မည်'),
  'logout_all_q': (
    'This phone is signed out too. Go on?',
    'ဤဖုန်းမှလည်း ထွက်ပါမည်။ ဆက်လုပ်မလား။',
  ),
  'changepin_t': ('Change PIN', 'PIN ပြောင်းမည်'),
  'cur_pin': ('Enter your current PIN', 'လက်ရှိ PIN ထည့်ပါ'),
  'changephone_t': ('Change phone number', 'ဖုန်းနံပါတ် ပြောင်းမည်'),
  'changephone_b': (
    'We will send a code to the new number.',
    'နံပါတ်အသစ်သို့ ကုဒ် ပို့ပါမည်။',
  ),
  'new_number': ('New number', 'နံပါတ်အသစ်'),
  'your_pin': ('Your PIN', 'သင့် PIN'),
};

Iterable<String> get textKeys => _t.keys;

String text(String lang, String key, [Map<String, Object> args = const {}]) {
  final p = _t[key];
  if (p == null) return key;
  var s = lang == 'my' ? p.$2 : p.$1;
  // `{n|try|tries}` is "1 try" or "2 tries". Burmese has one form for both.
  s = s.replaceAllMapped(_count, (m) {
    final n = '${args[m[1]] ?? '{${m[1]}}'}';
    return '$n ${n == '1' ? m[2] : m[3]}';
  });
  for (final e in args.entries) {
    s = s.replaceAll('{${e.key}}', '${e.value}');
  }
  return s;
}

final _count = RegExp(r'\{(\w+)\|([^|{}]+)\|([^{}]+)\}');

String msgText(String lang, Msg m) => text(lang, m.key, m.args);

/// `low_confidence:nrc_no` as a sentence.
String reasonText(String lang, String reason) {
  final p = reason.split(':');
  return text(lang, 'r_${p[0]}', {'f': p.length > 1 ? text(lang, p[1]) : ''});
}
