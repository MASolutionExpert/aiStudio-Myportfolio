# Portfolio

سایت پورتفولیو و پنل مدیریت آن (Next.js 15 + SQLite). روی سرور Ubuntu یا Debian با systemd و nginx اجرا می‌شود؛ بدون Docker و ردیس، و بدون Build روی سرور.

## پیش‌نیاز

- سرور Ubuntu 22.04 به بالا یا Debian 12 به بالا (x86_64 یا arm64)
- دسترسی `sudo`
- دامنه‌ای که رکورد A آن به IP سرور اشاره کند
- پورت‌های 80 و 443 باز
- دسترسی سرور به `github.com` و مخازن apt

## نصب و آپدیت (یک دستور)

همین دستور بار اول **نصب** می‌کند و دفعه‌های بعد **آپدیت**:

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
```

بار اول این‌ها پرسیده می‌شود:

1. دامنه
2. ایمیل برای گواهی SSL
3. نام کاربری، ایمیل و رمز ادمین (رمز خالی یعنی ساخت خودکار)

در پایان آدرس سایت چاپ می‌شود. پنل مدیریت در `/admin` است.

### نسخهٔ آزمایشی (پیش از merge)

```bash
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/perf/overhaul/install.sh | sudo PORTFOLIO_REF=perf/overhaul bash
```

## آپدیت روزمره

```bash
sudo portfolio update
```

- سروری که نسخهٔ `rc` دارد آخرین `rc` را می‌گیرد؛ سرور stable آخرین stable را.
- پیش از آپدیت بکاپ گرفته می‌شود و اگر نسخهٔ تازه بالا نیاید، نسخهٔ قبلی برمی‌گردد.
- داده‌ها، فایل‌های آپلودی و تنظیمات حفظ می‌شوند.
- تنظیمات nginx و سرویس هم همراه نسخهٔ تازه به‌روز می‌شوند.

نسخهٔ مشخص: `sudo portfolio update --release=v0.7.0-rc.2`

## دستورهای دیگر

| دستور | کار |
|---|---|
| `sudo portfolio status` | نسخه و وضعیت سرویس |
| `sudo portfolio logs --follow` | لاگ زنده |
| `sudo portfolio doctor` | عیب‌یابی |
| `sudo portfolio backup` | بکاپ |
| `sudo portfolio restore <file>` | بازیابی |
| `sudo portfolio uninstall` | حذف برنامه (داده‌ها می‌ماند) |

## مسیرها

| مسیر | محتوا |
|---|---|
| `/etc/portfolio/portfolio.env` | تنظیمات و کلیدها |
| `/var/lib/portfolio` | دیتابیس، فایل‌ها و بکاپ‌ها |
| `/opt/portfolio` | نسخه‌های برنامه |

## روند انتشار

1. کار روی برنچ جدا و Pull Request
2. CI: تست، build، تست نصب روی ماشین تمیز؛ سپس انتشار `rc`
3. تست روی سرور
4. merge و stable فقط با تأیید مالک ([جزئیات](docs/RELEASE-PROCESS.md))

## توسعه

```bash
npm ci && cp .env.example .env && npm run dev
```
