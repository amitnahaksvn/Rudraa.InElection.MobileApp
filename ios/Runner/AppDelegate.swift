import Flutter
import GoogleMobileAds
import UIKit
import google_mobile_ads

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    FLTGoogleMobileAdsPlugin.registerNativeAdFactory(
      engineBridge.pluginRegistry, factoryId: "feedStory", nativeAdFactory: FeedStoryAdFactory())
    FLTGoogleMobileAdsPlugin.registerNativeAdFactory(
      engineBridge.pluginRegistry, factoryId: "storyBadge", nativeAdFactory: StoryBadgeAdFactory())
  }
}

/// An AdMob native ad drawn like a story of the feed: media on top, then the
/// rounded panel with headline, attribution, text and a link.
class FeedStoryAdFactory: NSObject, FLTNativeAdFactory {
  func createNativeAd(
    _ nativeAd: NativeAd, customOptions: [AnyHashable: Any]? = nil
  ) -> NativeAdView? {
    let dark = customOptions?["dark"] as? Bool ?? true
    let sponsored = customOptions?["label"] as? String ?? "Sponsored"
    let ink: UIColor = dark ? .white : UIColor(white: 0.1, alpha: 1)

    let view = NativeAdView()
    let media = MediaView()
    media.contentMode = .scaleAspectFit
    media.mediaContent = nativeAd.mediaContent

    let panel = UIView()
    panel.backgroundColor =
      dark
      ? UIColor(red: 0.004, green: 0.165, blue: 0.251, alpha: 0.7)
      : UIColor(white: 1, alpha: 0.8)
    panel.layer.cornerRadius = 26
    panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]

    func label(_ text: String?, _ font: UIFont, _ color: UIColor, lines: Int) -> UILabel {
      let l = UILabel()
      l.text = text
      l.font = font
      l.textColor = color
      l.numberOfLines = lines
      return l
    }
    let base = UIFont.systemFont(ofSize: 18, weight: .semibold)
    let serif = base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 18) }
    let headline = label(nativeAd.headline, serif ?? base, ink, lines: 2)
    let attribution = label(
      [nativeAd.advertiser, sponsored].compactMap { $0 }.joined(separator: " · "),
      .systemFont(ofSize: 11.5), ink.withAlphaComponent(0.7), lines: 1)
    let body = label(nativeAd.body, .systemFont(ofSize: 15), ink.withAlphaComponent(0.9), lines: 6)

    let action = UIButton(type: .system)
    action.setTitle(nativeAd.callToAction.map { "\($0)  ›" }, for: .normal)
    action.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
    action.tintColor =
      dark
      ? UIColor(red: 0.23, green: 0.79, blue: 0.86, alpha: 1)
      : UIColor(red: 0.02, green: 0.45, blue: 0.55, alpha: 1)
    action.contentHorizontalAlignment = .leading
    // The SDK handles the tap on the ad view.
    action.isUserInteractionEnabled = false

    let text = UIStackView(arrangedSubviews: [headline, attribution, body])
    text.axis = .vertical
    text.spacing = 9

    for sub in [media, panel] {
      sub.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(sub)
    }
    for sub in [text, action] {
      sub.translatesAutoresizingMaskIntoConstraints = false
      panel.addSubview(sub)
    }
    NSLayoutConstraint.activate([
      media.topAnchor.constraint(equalTo: view.topAnchor),
      media.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      media.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      media.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.4),
      panel.topAnchor.constraint(equalTo: media.bottomAnchor),
      panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      panel.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      text.topAnchor.constraint(equalTo: panel.topAnchor, constant: 16),
      text.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),
      text.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
      text.bottomAnchor.constraint(lessThanOrEqualTo: action.topAnchor, constant: -8),
      action.leadingAnchor.constraint(equalTo: text.leadingAnchor),
      action.trailingAnchor.constraint(equalTo: text.trailingAnchor),
      action.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -16),
      action.heightAnchor.constraint(equalToConstant: 44),
    ])

    view.mediaView = media
    view.headlineView = headline
    view.advertiserView = attribution
    view.bodyView = body
    view.callToActionView = action
    view.nativeAd = nativeAd
    return view
  }
}

/// The one-line AdMob ad at the foot of a story: icon, headline, label, action.
class StoryBadgeAdFactory: NSObject, FLTNativeAdFactory {
  func createNativeAd(
    _ nativeAd: NativeAd, customOptions: [AnyHashable: Any]? = nil
  ) -> NativeAdView? {
    let dark = customOptions?["dark"] as? Bool ?? true
    let sponsored = customOptions?["label"] as? String ?? "Sponsored"
    let ink: UIColor = dark ? .white : UIColor(white: 0.1, alpha: 1)

    let view = NativeAdView()
    view.backgroundColor = ink.withAlphaComponent(0.08)
    view.layer.cornerRadius = 12
    view.clipsToBounds = true

    let icon = UIImageView(image: nativeAd.icon?.image)
    icon.contentMode = .scaleAspectFill
    icon.layer.cornerRadius = 8
    icon.clipsToBounds = true
    icon.isHidden = nativeAd.icon == nil

    let headline = UILabel()
    headline.text = nativeAd.headline
    headline.font = .systemFont(ofSize: 12.5, weight: .semibold)
    headline.textColor = ink

    let detail = UILabel()
    detail.text = [sponsored, nativeAd.advertiser ?? nativeAd.body]
      .compactMap { $0 }.joined(separator: " · ")
    detail.font = .systemFont(ofSize: 10.5)
    detail.textColor = ink.withAlphaComponent(0.7)

    let action = UILabel()
    action.text = nativeAd.callToAction
    action.font = .systemFont(ofSize: 12, weight: .semibold)
    action.textColor =
      dark
      ? UIColor(red: 0.23, green: 0.79, blue: 0.86, alpha: 1)
      : UIColor(red: 0.02, green: 0.45, blue: 0.55, alpha: 1)
    action.setContentCompressionResistancePriority(.required, for: .horizontal)
    action.setContentHuggingPriority(.required, for: .horizontal)

    let text = UIStackView(arrangedSubviews: [headline, detail])
    text.axis = .vertical
    text.spacing = 3

    let row = UIStackView(arrangedSubviews: [icon, text, action])
    row.alignment = .center
    row.spacing = 10
    row.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(row)
    NSLayoutConstraint.activate([
      icon.widthAnchor.constraint(equalToConstant: 40),
      icon.heightAnchor.constraint(equalToConstant: 40),
      row.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
      // Room for the AdChoices mark in the top corner.
      row.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -22),
      row.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])

    view.iconView = icon
    view.headlineView = headline
    view.bodyView = detail
    view.callToActionView = action
    view.nativeAd = nativeAd
    return view
  }
}
