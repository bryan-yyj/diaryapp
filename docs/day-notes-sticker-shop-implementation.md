# Day Notes · Sticker shop implementation

Day Notes stays free, with no subscription. The shop sells optional, reusable sticker packs as one-time purchases. Start with a free starter sheet and one paid pack. Keep the other selected packs ready for later releases.

## Shop and editor

Open the **Sticker Shop** from **Decorate**. Show each pack’s cover, sticker count, full-color previews, local price, and **Owned** state. Let people try a few stickers on a sample diary page before buying. Keep purchase prompts inside the shop. After purchase, show **Use stickers** to return to the decoration tray.

Bundle the first packs with the iOS app for offline use. Give each pack a stable ID and map each paid pack to one App Store product ID. Give every sticker a stable asset ID. Save each placement in SwiftData with its entry ID, asset ID, and slot ID. Render it as a separate layer in a photo corner, photo edge, or note margin. Purchases restore access to the pack. Restoring journal entries follows the diary’s backup behavior.

## Apple stack and purchase flow

Use **StoreKit 2** with a custom SwiftUI shop so previews match the paper diary. Register each paid pack as a **non-consumable In-App Purchase** in App Store Connect. Use StoreKit as the source of ownership. The first version needs no Day Notes account, Cloudflare endpoint, or purchase database. [Apple In-App Purchase API](https://developer.apple.com/documentation/storekit/in-app-purchase) · [Product types and setup](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases)

1. **Load products.** Use `Product.products(for:)` and show `Product.displayPrice`. Keep previews usable if the store is unavailable and let the user retry loading prices.
2. **Buy.** Call `product.purchase()` and let Apple present the payment sheet. Unlock only after verifying the result, deliver the pack to the tray, then call `transaction.finish()`. Show a quiet pending state for Ask to Buy. Keep the editor usable through cancellations and errors.
3. **Restore and reconcile.** Start a `Transaction.updates` listener at app launch and load owned product IDs from verified `Transaction.currentEntitlements`. Process updates idempotently. Provide **Restore Purchases** in the shop and Settings. Call `AppStore.sync()` only when tapped, then reload entitlements. When a purchase is revoked, disable new placements from that pack and preserve stickers already placed in diary entries. [Transaction lifecycle](https://developer.apple.com/documentation/storekit/transaction) · [Restore with AppStore.sync()](https://developer.apple.com/documentation/storekit/appstore/sync())

## What to sell first

| Offer | Proposed rollout |
| --- | --- |
| **Free starter sheet** | Give everyone a few colored stars, a paper plane, and washi tape to learn the editor. |
| **Goose Behaviour** | First paid pack. Pair Duckhive’s goose poses with original Day Notes captions and color-matched accents. Try the App Store price point nearest **S$1.99**. |
| **Cozy Shops, Oreo Doodle, Desk Daydreams, Super Cute Cafe** | Release individually based on interest. Curate each around a diary theme and add matching tape or captions. Test a price near **S$2.99** for larger packs. |

The prices are starting hypotheses. Configure prices in App Store Connect and display the storefront price from StoreKit. Sell the convenience of a coordinated, reusable collection inside the diary. Show what’s included and say **One-time purchase** on the pack page. Keep the first release to individual packs so buyers can tell exactly what they already own. Use App Store Connect sales reports and feedback on the sample page to choose the next release. [Apple pricing setup](https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/set-a-price-for-an-in-app-purchase/)

## Release

- Accept the Paid Apps Agreement and complete banking and tax setup. Add each product’s ID, localized name and description, price, and review screenshot in App Store Connect. Submit the first purchase with the app version that introduces the shop.
- Test success, cancellation, pending approval, refunds, reinstall and restore, and offline use of owned assets. Start with a `.storekit` configuration in Xcode, then validate App Store Connect products in Sandbox and TestFlight.
- Follow `day-notes-sticker-packs-and-licenses.md` for source URLs, credits, and Oreo Doodle’s bundled MIT notice. In App Review notes, give the path from **Decorate** to the shop, **Restore Purchases**, and **Artwork & Licenses**.

[StoreKit testing in Xcode](https://developer.apple.com/documentation/xcode/setting-up-storekit-testing-in-xcode) · [Sandbox testing](https://developer.apple.com/help/app-store-connect/test-in-app-purchases/overview-of-testing-in-sandbox) · [Submit an In-App Purchase](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/)
