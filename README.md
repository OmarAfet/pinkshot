<div dir="rtl">

<img src="docs/icon.png" width="96" alt="">

# تطبيق Pinkshot

اللغة: العربية | [English](README.en.md)

صوّر جزءًا من شاشة الماك، وارسم عليه بالوردي، والصقه في أي مكان. يعمل من شريط القوائم ويستهلك حوالي 12 ميجابايت من الذاكرة.

[جرّبه في الموقع](https://omarafet.github.io/pinkshot/)

<img src="docs/banner.png" alt="صوّر، حدّد، الصق">

## التثبيت

الصق هذا في وكيل الذكاء الاصطناعي:

</div>

```
Install Pinkshot on this Mac. Follow https://omarafet.github.io/pinkshot/agents.md
```

<div dir="rtl">

أو الصق هذا في Terminal، والسطر نفسه يحدّث التطبيق:

</div>

```sh
curl -fsSL https://omarafet.github.io/pinkshot/install.sh | bash
```

<div dir="rtl">

بعدها فعّل الإذن: في نافذة Pinkshot اضغط Open Settings، ثم فعّل Pinkshot، ثم اختر Quit & Reopen. يحتاج التطبيق macOS 14 أو أحدث.

تستطيع أيضًا [تنزيل التطبيق مباشرة](https://github.com/OmarAfet/pinkshot/releases/latest/download/Pinkshot.zip). سيمنعه macOS في أول مرة لأنه غير مسجّل لدى Apple. للسماح به افتح System Settings ثم Privacy & Security واختر Open Anyway.

## الاستخدام

| الخطوة | ماذا تفعل |
|-|-|
| حدّد جزءًا من الشاشة | اضغط Shift + Command + 2 (زر المسافة يختار نافذة كاملة، وEsc يلغي) |
| ارسم | اسحب لترسم خطًا، واضغط لتضع نقطة |
| تراجع | اضغط Command + Z |
| انسخ وأغلق | اضغط Shift + Command + 2 مرة ثانية، أو Return |
| صوّر وانسخ مباشرة دون رسم | اضغط Shift + Command + 1 |
| أغلق دون نسخ | اضغط Esc |

من أيقونة التطبيق في شريط القوائم تستطيع أن توقفه، أو تغيّر الاختصار، أو تمنع فتحه مع تشغيل الماك.

## الخصوصية

لا يتصل Pinkshot بالإنترنت أبدًا. الصورة تُنسخ لك فقط: يكتب macOS ملفًا مؤقتًا أثناء التحديد، ويحذفه Pinkshot فور قراءته.

يطلب macOS إذن تسجيل الشاشة من كل تطبيق يصوّرها، ولا يفعّل هذا الإذن إلا أنت.

## التعديل

اللون وسمك القلم وحجم النافذة في الملف [`src/Look.swift`](src/Look.swift). تحتاج Xcode لبناء التطبيق:

</div>

```sh
git clone https://github.com/OmarAfet/pinkshot.git
cd pinkshot
./build.sh        # يبني التطبيق ويثبّته ويشغّله
./build.sh test   # يشغّل الاختبارات
```

<div dir="rtl">

أسباب القرارات التقنية موجودة في [النسخة الإنجليزية](README.en.md#decisions).

## إزالة التطبيق

أوقف "Open at Login" من القائمة، ثم أغلق Pinkshot، ثم احذفه من مجلد التطبيقات.

## الرخصة

التطبيق مفتوح المصدر برخصة [MIT](LICENSE)، وخط العناوين في الموقع هو Rubik برخصة [OFL](docs/fonts/OFL.txt).

<p align="center"><b>صنع بفخر في السعودية 🇸🇦</b></p>

</div>
