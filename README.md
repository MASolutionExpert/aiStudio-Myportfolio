<div align="center">

# Mohammadreza Alborzi — Portfolio

**A fast, self-hosted portfolio website with its own lightweight CMS**

[![Release](https://img.shields.io/github/v/release/MASolutionExpert/aiStudio-Myportfolio?color=B3264A&label=stable)](https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases/latest)
[![CI](https://github.com/MASolutionExpert/aiStudio-Myportfolio/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/MASolutionExpert/aiStudio-Myportfolio/actions/workflows/ci.yml)
![Next.js](https://img.shields.io/badge/Next.js-16-black?logo=nextdotjs)
![SQLite](https://img.shields.io/badge/SQLite-Prisma-003B57?logo=sqlite)
![Platform](https://img.shields.io/badge/Ubuntu%20%7C%20Debian-x64%20%7C%20arm64-E95420?logo=ubuntu&logoColor=white)

<img src="docs/screenshots/home.jpg" alt="صفحهٔ اصلی سایت" width="100%">

</div>

<div dir="rtl">

سایت پورتفولیو و پنل مدیریت آن در یک برنامه. با **یک دستور** روی سرور شخصی نصب می‌شود و با همان دستور آپدیت می‌شود: بدون Docker، بدون ردیس و بدون Build روی سرور.

## ✨ امکانات

| | |
|---|---|
| 🎨 **ظاهر** | طراحی تیره و اختصاصی، واکنش‌گرا، دوزبانه (انگلیسی و فارسی) |
| ⚡ **سرعت** | انیمیشن اسکرول، hover و نشانگر موس بدون کتابخانه؛ کش داخلی؛ فایل‌های ثابت مستقیم از nginx با gzip و HTTP/2 |
| 🛠 **پنل مدیریت** | صفحه‌ها، پروژه‌ها، سوابق، مهارت‌ها، منو، رسانه و درخواست‌های مشاوره |
| 🔐 **امنیت** | رمز با Argon2id، محافظت CSRF، هدرهای امنیتی، ثبت رویدادها و HTTPS خودکار |
| 🔄 **آپدیت امن** | بکاپ پیش از آپدیت و برگشت خودکار اگر نسخهٔ تازه بالا نیاید |

## 🚀 نصب

**پیش‌نیاز:** سرور Ubuntu 22.04+ یا Debian 12+، دسترسی `sudo`، دامنه‌ای که به IP سرور اشاره کند و پورت‌های 80 و 443 باز.

</div>

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

<div dir="rtl">

نصب‌کننده دامنه، ایمیل SSL و مشخصات ادمین را می‌پرسد (رمز خالی یعنی ساخت خودکار). در پایان سایت روی دامنه و پنل مدیریت روی `/admin` آماده است.

## 🔄 آپدیت

</div>

```bash
sudo portfolio update
```

<div dir="rtl">

داده‌ها، فایل‌های آپلودی و تنظیمات حفظ می‌شوند. اجرای دوبارهٔ دستور نصب هم همین کار را می‌کند.

> **از نسخهٔ آزمایشی (`rc`) به پایدار:** سرور `rc` خودبه‌خود در کانال آزمایشی می‌ماند. یک بار دستور نصب بالا را با نام نسخه اجرا کنید (شمارهٔ نسخه از صفحهٔ [Releases](https://github.com/MASolutionExpert/aiStudio-Myportfolio/releases/latest)):

</div>

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash -s -- --release=v0.7.0
```

<div dir="rtl">

## ☁️ استفاده از Cloudflare (اختیاری)

سایت روی سرور خودتان اجرا می‌شود و Cloudflare جلوی آن قرار می‌گیرد (CDN و پنهان‌شدن IP سرور). این پروژه روی Cloudflare Workers یا Pages اجرا **نمی‌شود**، چون به دیسک سرور (SQLite و فایل‌ها) و کتابخانه‌های بومی Node نیاز دارد.

1. ابتدا سایت را بدون پروکسی نصب کنید (ابر خاکستری، **DNS only**) تا گواهی SSL صادر شود.
2. بعد رکورد دامنه را روی **Proxied** (ابر نارنجی) بگذارید.
3. در بخش **SSL/TLS** حالت **Full (strict)** را انتخاب کنید.
4. گزینهٔ **Rocket Loader** را خاموش بگذارید و برای `/admin` و `/api` قانون کش نسازید.

نصب‌کننده IP واقعی بازدیدکننده را از Cloudflare می‌خواند تا محدودیت تلاش ورود برای هر کاربر جدا باشد. اگر از Cloudflare استفاده نکنید، این تنظیم اثری ندارد.

## 🧰 مدیریت سرور

| دستور | کار |
|---|---|
| `sudo portfolio status` | نسخه و وضعیت سرویس |
| `sudo portfolio logs --follow` | لاگ زنده |
| `sudo portfolio doctor` | عیب‌یابی |
| `sudo portfolio backup` | گرفتن بکاپ |
| `sudo portfolio restore <file>` | بازیابی بکاپ |
| `sudo portfolio update --release=<tag>` | نصب یک نسخهٔ مشخص |
| `sudo portfolio uninstall` | حذف برنامه (داده‌ها می‌ماند) |

| مسیر روی سرور | محتوا |
|---|---|
| `/etc/portfolio/portfolio.env` | تنظیمات و کلیدها |
| `/var/lib/portfolio` | دیتابیس، فایل‌ها و بکاپ‌ها |
| `/opt/portfolio` | نسخه‌های برنامه |

## 📱 نماها

</div>

<div align="center">
<img src="docs/screenshots/mobile.jpg" alt="نمای موبایل" width="28%">
<img src="docs/screenshots/contact.jpg" alt="صفحهٔ تماس" width="68%">
</div>

<div dir="rtl">

## 🧱 ساختار

</div>

```mermaid
flowchart LR
    U[Visitor] -->|HTTPS| N[nginx]
    N -->|static files| F[(Release files)]
    N --> A[Next.js 16<br/>systemd service]
    A --> D[(SQLite + Prisma)]
    A --> M[(Media storage)]
```

<div dir="rtl">

## 👨‍💻 توسعه

</div>

```bash
npm ci
cp .env.example .env
npm run dev
```

<div dir="rtl">

هر تغییر از مسیر Pull Request، تست خودکار، نصب آزمایشی روی ماشین تمیز و سپس تأیید مالک منتشر می‌شود. جزئیات: [روند انتشار](docs/RELEASE-PROCESS.md) · [وضعیت](STATUS.md) · [نقشهٔ راه](ROADMAP.md) · [امنیت](SECURITY.md)

</div>
