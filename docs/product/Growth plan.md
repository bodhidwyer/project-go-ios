---
type: product
updated: 2026-12-14
tags: [growth, marketing, aso, launch]
---

# Stride growth plan

Stride grows on three things the chart leaders can't copy quickly: no account, an AI coach that never leaves the phone, and a free core that rivals charge for. The plan spends no money until the App Store page converts, and it measures everything with App Store Connect's own analytics, because Stride ships no analytics SDK. The comparison behind it is [[Competitor comparison 2026-12]]; the TikTok side is the existing [Stride TikTok growth plan](https://claude.ai/artifact/CJ3zbP85ZL1Zag6ZLt41p6).

## Targets for the first 90 days

| Measure | Day 30 | Day 90 | Where to read it |
|---|---|---|---|
| Product page conversion (page views to downloads) | 30% | 40% | App Store Connect, Analytics, Acquisition |
| First downloads | 1,000 | 10,000 | Analytics, Overview |
| Ratings | 25 at 4.6+ | 200 at 4.7+ | Ratings and Reviews |
| Day-7 retention | 25% | 30% | Analytics, Retention |
| Plus trial starts per 100 downloads | 4 | 6 | Sales and Trends, Subscriptions |
| Trial to paid | 40% | 50% | Subscriptions, Retention |

These are typical figures for a free Health & Fitness app with a soft paywall; revise them after the first two weeks of real data.

## 1. App Store search (free, starts on launch day)

- **Name, subtitle, keywords:** in [[App Store submission pack]]. The name carries "Walking" and "Recovery", the subtitle carries "Steps", "sleep" and "coach", and the keyword field covers pedometer, step counter, water tracker, hydration, HRV, GPS, route, hike, streak, readiness and habit without repeating a word.
- **Screenshots:** six framed shots, each selling one outcome, first one at 9:41 with full rings. Swap the order after two weeks if Analytics shows page views without downloads.
- **Product Page Optimization:** from week 3, test the first screenshot (scores vs walk recording) and the icon background. Apple splits traffic and reports the winner; no SDK needed.
- **Custom Product Pages:** three pages, each with its own screenshots and promo text, used for links from each channel:
    1. Walkers: Record a walk, spoken splits, walking plans.
    2. Recovery: Sleep, Recovery and Strain, Apple Watch.
    3. Privacy: no account, on-device coach.
- **Localization (next build):** add Spanish, German, French, Japanese and Brazilian Portuguese listings first. A localized listing alone can lift downloads in those stores even before the app itself is translated.

## 2. Ratings (built into the app)

- The review prompt asks after three good moments (a step goal met, a walk of 500 m or more saved), never in the first three days, at most twice a year (`ReviewPromptPolicy`).
- Reply to every review in the first month from App Store Connect, especially the 1- and 2-star ones. Fixing a bug someone reported and telling them in a reply often turns a rating around.
- Never ask for 5 stars or gate the prompt on happiness questions; Apple rejects that.

## 3. Launch week

| Day | Channel | What |
|---|---|---|
| Mon | Apple | Submit the featuring nomination (App Store Connect, Apps, Featuring, Nominations): new app, on-device Apple Intelligence, Watch, Live Activities, Control Center, iPhone Duo layout. Apple wants it 3 or more weeks before a date, so send it as soon as the build is in review. |
| Tue | App Store | Release, with the walkers' product page as the default. |
| Tue | Reddit | r/iosapps and r/AppleWatch launch posts (drafts below). Answer every comment for 48 hours. |
| Wed | Product Hunt | Launch at 12:01 am Pacific. Gallery: the six framed screenshots and the 60-second film. |
| Thu | Hacker News | Show HN, angle: on-device Foundation Models and no backend. |
| Fri | TikTok | First three slideshows from the TikTok plan, linking the matching custom product page. |
| Sat | r/walking, r/hiking | Walk-recording angle, only where the subreddit allows app posts. |

### Draft posts

**r/iosapps:** "I built Stride, a walking and recovery app with no account and an AI coach that runs entirely on your iPhone. It reads Apple Health, gives you Sleep, Recovery and Strain scores each morning, records walks with GPS and spoken splits, and logs water from Control Center. Free; Plus adds zone walks, route history and long-range trends. I'd love feedback on what's missing."

**Product Hunt tagline (60):** "Walking, sleep and recovery, with a coach that stays on device"

**Show HN:** "Show HN: Stride, a fitness app with no server: HealthKit, on-device Foundation Models and a Swift package built on Linux"

## 4. Content (from week 2)

- **TikTok and Reels:** the three accounts in the TikTok plan, two slideshows a day each. Hooks that fit Stride: "My recovery score said rest. I walked anyway.", "Your Apple Watch already knows how you slept", "I record every walk without Strava".
- **YouTube Shorts:** the same slideshows, no extra work.
- **App Store In-App Events** (free placement in search and the Today tab):
    - January: "New Year step streak", 31 days, a walking plan that starts at your current average.
    - March: "Spring 10k challenge", a private challenge link to share with friends.
    - Every quarter: a "Recovery week" with rest days that don't break streaks.
- **Blog on the website:** one post a month on a topic people search for: "How many steps a day do you need", "What HRV means for recovery", "Is walking enough exercise". Each ends with the App Store badge.

## 5. Word of mouth (built into the app)

- Private challenge links (Plus) bring friends in. Today they are `stride://` links, which only open for people who already have Stride. Next build: send them through a page on the website that opens Stride when it's installed and the App Store when it isn't (a universal link needs the site live first).
- The weekly share card is free; add a small "Made with Stride" line and the App Store link to it in the next build.
- Family Sharing on Plus turns one buyer into up to six users.

## 6. Pricing and paywall tests (from month 2)

- Start at $4.99 a month, $29.99 a year with a 7-day trial, $69.99 lifetime.
- Month 2: test a 14-day trial against 7 days using an introductory offer change.
- Month 3: run a win-back offer (App Store Connect, Subscriptions, Win-back offers) for lapsed subscribers.
- Offer codes for creators and press: 50 one-year codes per quarter.

## 7. Spending, only after page conversion passes 35%

- Apple Search Ads Advanced on "pedometer", "step counter", "walking app", "hydration tracker", capped at $10 a day, exact match, for two weeks. Keep a keyword only if the cost per trial start is under $6.
- No paid tools, agencies or account farms without the owner's go-ahead.

## Weekly routine (30 minutes, Mondays)

1. App Store Connect Analytics: page views, conversion, downloads, retention.
2. Subscriptions: trials, conversions, churn.
3. Reply to new reviews.
4. Pick one thing to change this week (a screenshot, a keyword, a promo text line) and note it here with the date, so the next week can tell whether it worked.

## What only the owner can do

- Sign in to App Store Connect for nominations, In-App Events, product page tests, offer codes and Search Ads.
- Create the TikTok, Reddit, Product Hunt and Hacker News accounts and post (each site requires a real person).
- Approve any spending.
