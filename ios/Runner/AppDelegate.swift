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
    FlutterMethodChannel(
      name: "civix/ads", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      guard call.method == "identity", let key = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      result(AdIdentities.take(key))
    }
  }
}

/// What each loaded ad says, kept until Dart asks. AdMob gives no id to tell
/// ads apart by, so the advertiser and headline stand for one.
enum AdIdentities {
  private static var byKey: [String: String] = [:]

  static func note(_ nativeAd: NativeAd, options: [AnyHashable: Any]?) {
    guard let key = options?["key"] as? String else { return }
    byKey[key] = [nativeAd.advertiser, nativeAd.headline].compactMap { $0 }
      .joined(separator: " | ")
  }

  static func take(_ key: String) -> String? { byKey.removeValue(forKey: key) }
}

/// An AdMob native ad as a whole page of the feed. A video fills it, with its
/// words over the foot. A picture is shown whole, at its own shape, on a
/// background of its edge colour, with the words and a wide button under it.
class FeedStoryAdFactory: NSObject, FLTNativeAdFactory {
  func createNativeAd(
    _ nativeAd: NativeAd, customOptions: [AnyHashable: Any]? = nil
  ) -> NativeAdView? {
    AdIdentities.note(nativeAd, options: customOptions)
    let sponsored = customOptions?["label"] as? String ?? "Sponsored"
    return nativeAd.mediaContent.hasVideoContent
      ? fullPageVideo(nativeAd, sponsored: sponsored)
      : fullPagePicture(nativeAd, sponsored: sponsored)
  }

  private func fullPagePicture(_ nativeAd: NativeAd, sponsored: String) -> NativeAdView {
    let view = NativeAdView()
    let picture = nativeAd.mediaContent.mainImage ?? nativeAd.images?.first?.image
    view.backgroundColor =
      picture?.pageColor ?? UIColor(red: 0.004, green: 0.165, blue: 0.251, alpha: 1)

    let media = MediaView()
    media.contentMode = .scaleAspectFit
    media.mediaContent = nativeAd.mediaContent

    func label(_ text: String?, _ font: UIFont, _ alpha: CGFloat, lines: Int) -> UILabel {
      let l = UILabel()
      l.text = text
      l.font = font
      l.textColor = UIColor.white.withAlphaComponent(alpha)
      l.numberOfLines = lines
      l.isHidden = text == nil
      return l
    }

    let chip = UIView()
    chip.backgroundColor = UIColor.white.withAlphaComponent(0.16)
    chip.layer.cornerRadius = 12
    let mark = label(sponsored, .systemFont(ofSize: 12, weight: .semibold), 1, lines: 1)

    let icon = UIImageView(image: nativeAd.icon?.image)
    icon.contentMode = .scaleAspectFill
    icon.layer.cornerRadius = 13
    icon.clipsToBounds = true
    icon.isHidden = nativeAd.icon == nil

    let base = UIFont.systemFont(ofSize: 21, weight: .semibold)
    let serif = base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 21) }
    let headline = label(nativeAd.headline, serif ?? base, 1, lines: 2)
    let small = UIFont.systemFont(ofSize: 13)
    let advertiser = label(nativeAd.advertiser, small, 0.75, lines: 1)
    let stars = label(
      nativeAd.starRating.map { String(format: "★ %.1f", $0.doubleValue) }, small, 0.75, lines: 1)
    let price = label(nativeAd.price, small, 0.75, lines: 1)
    let store = label(nativeAd.store, small, 0.75, lines: 1)
    let body = label(nativeAd.body, .systemFont(ofSize: 15), 0.9, lines: 4)

    let action = UIButton(type: .system)
    action.setTitle(nativeAd.callToAction, for: .normal)
    action.titleLabel?.font = .systemFont(ofSize: 17, weight: .bold)
    action.setTitleColor(UIColor(red: 0.004, green: 0.165, blue: 0.251, alpha: 1), for: .normal)
    action.backgroundColor = UIColor(red: 0.23, green: 0.79, blue: 0.86, alpha: 1)
    action.layer.cornerRadius = 26
    action.isHidden = nativeAd.callToAction == nil
    // The SDK handles the tap on the ad view.
    action.isUserInteractionEnabled = false

    // The last, empty view takes the width the facts leave over.
    let facts = UIStackView(arrangedSubviews: [advertiser, stars, price, store, UIView()])
    facts.spacing = 10
    let title = UIStackView(arrangedSubviews: [headline, facts])
    title.axis = .vertical
    title.spacing = 6
    let row = UIStackView(arrangedSubviews: [icon, title])
    row.alignment = .center
    row.spacing = 14
    let words = UIStackView(arrangedSubviews: [row, body, action])
    words.axis = .vertical
    words.spacing = 16

    for sub in [media, chip, words] {
      sub.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(sub)
    }
    mark.translatesAutoresizingMaskIntoConstraints = false
    chip.addSubview(mark)

    // The picture's room. The media view is the picture's own shape and as big
    // as the room allows, so the plain background is not part of the ad's tap.
    let room = UILayoutGuide()
    view.addLayoutGuide(room)
    // Its size is the constraints' business: left to the picture's own, a big
    // one squeezes the words.
    for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
      media.setContentCompressionResistancePriority(UILayoutPriority(1), for: axis)
      media.setContentHuggingPriority(UILayoutPriority(1), for: axis)
    }
    let ratio = nativeAd.mediaContent.aspectRatio
    let wide = media.widthAnchor.constraint(equalTo: view.widthAnchor)
    wide.priority = UILayoutPriority(700)
    let shape: NSLayoutConstraint
    if ratio > 0 {
      shape = media.widthAnchor.constraint(equalTo: media.heightAnchor, multiplier: ratio)
    } else {
      shape = media.heightAnchor.constraint(equalTo: room.heightAnchor)
      shape.priority = UILayoutPriority(700)
    }

    NSLayoutConstraint.activate([
      chip.topAnchor.constraint(equalTo: view.topAnchor, constant: 14),
      chip.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
      chip.heightAnchor.constraint(equalToConstant: 24),
      mark.centerYAnchor.constraint(equalTo: chip.centerYAnchor),
      mark.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 10),
      mark.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
      room.topAnchor.constraint(equalTo: chip.bottomAnchor, constant: 12),
      room.bottomAnchor.constraint(equalTo: words.topAnchor, constant: -20),
      media.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      media.centerYAnchor.constraint(equalTo: room.centerYAnchor),
      media.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor),
      media.heightAnchor.constraint(lessThanOrEqualTo: room.heightAnchor),
      wide,
      shape,
      icon.widthAnchor.constraint(equalToConstant: 56),
      icon.heightAnchor.constraint(equalToConstant: 56),
      words.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
      words.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
      // Well clear of the app's summary button, which reaches 15pt into the page.
      words.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -32),
      action.heightAnchor.constraint(equalToConstant: 52),
    ])

    view.mediaView = media
    view.iconView = icon
    view.headlineView = headline
    view.advertiserView = advertiser
    view.starRatingView = stars
    view.priceView = price
    view.storeView = store
    view.bodyView = body
    view.callToActionView = action
    view.nativeAd = nativeAd
    return view
  }

  /// The video fills the page. Headline, attribution and button each sit in a
  /// wrapper of their own: without one the SDK lets no tap reach them while the
  /// video plays.
  private func fullPageVideo(_ nativeAd: NativeAd, sponsored: String) -> NativeAdView {
    let view = NativeAdView()
    view.backgroundColor = .black

    let media = MediaView()
    media.contentMode = .scaleAspectFit
    media.mediaContent = nativeAd.mediaContent

    let headline = UILabel()
    headline.text = nativeAd.headline
    let base = UIFont.systemFont(ofSize: 18, weight: .semibold)
    headline.font =
      base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 18) } ?? base
    headline.textColor = .white
    headline.numberOfLines = 2

    let attribution = UILabel()
    attribution.text = [nativeAd.advertiser, sponsored].compactMap { $0 }.joined(separator: " · ")
    attribution.font = .systemFont(ofSize: 11.5)
    attribution.textColor = UIColor.white.withAlphaComponent(0.8)

    let action = UIButton(type: .system)
    action.setTitle(nativeAd.callToAction, for: .normal)
    action.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
    action.setTitleColor(UIColor(red: 0.004, green: 0.165, blue: 0.251, alpha: 1), for: .normal)
    action.backgroundColor = UIColor(red: 0.23, green: 0.79, blue: 0.86, alpha: 1)
    action.layer.cornerRadius = 22
    action.isHidden = nativeAd.callToAction == nil
    // The SDK handles the tap on the ad view.
    action.isUserInteractionEnabled = false

    let shade = FadeToBlackView()
    for sub in [media, shade] {
      sub.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(sub)
    }
    let boxes = [headline, attribution, action].map { (asset: UIView) -> UIView in
      let box = UIView()
      box.translatesAutoresizingMaskIntoConstraints = false
      asset.translatesAutoresizingMaskIntoConstraints = false
      box.addSubview(asset)
      view.addSubview(box)
      NSLayoutConstraint.activate([
        asset.topAnchor.constraint(equalTo: box.topAnchor),
        asset.bottomAnchor.constraint(equalTo: box.bottomAnchor),
        asset.leadingAnchor.constraint(equalTo: box.leadingAnchor),
        asset.trailingAnchor.constraint(equalTo: box.trailingAnchor),
        box.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
        box.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
      ])
      return box
    }
    NSLayoutConstraint.activate([
      media.topAnchor.constraint(equalTo: view.topAnchor),
      media.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      media.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      media.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      shade.topAnchor.constraint(equalTo: boxes[0].topAnchor, constant: -56),
      shade.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      shade.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      shade.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      boxes[1].topAnchor.constraint(equalTo: boxes[0].bottomAnchor, constant: 6),
      boxes[2].topAnchor.constraint(equalTo: boxes[1].bottomAnchor, constant: 12),
      // Clear of the app's summary button, which reaches 15pt into the page.
      boxes[2].bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -24),
      action.heightAnchor.constraint(equalToConstant: 44),
    ])

    view.mediaView = media
    view.headlineView = headline
    view.advertiserView = attribution
    view.callToActionView = action
    view.nativeAd = nativeAd
    return view
  }
}

extension UIImage {
  /// The colour round the picture's edge, darkened until white words read on
  /// it. The middle value of the edge's pixels, so a logo or a hand reaching
  /// the edge does not tint it.
  var pageColor: UIColor? {
    let side = 16
    var pixels = [UInt8](repeating: 0, count: side * side * 4)
    let drawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
      guard let source = cgImage,
        let context = CGContext(
          data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8,
          bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.draw(source, in: CGRect(x: 0, y: 0, width: side, height: side))
      return true
    }
    guard drawn else { return nil }
    let edge = (0..<side * side).filter {
      $0 < side || $0 >= side * (side - 1) || $0 % side == 0 || $0 % side == side - 1
    }
    let rgb = (0..<3).map { channel -> CGFloat in
      let values = edge.map { pixels[$0 * 4 + channel] }.sorted()
      return CGFloat(values[values.count / 2]) / 255
    }
    let brightness = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]
    let dim = min(1, 0.3 / max(brightness, 0.001))
    return UIColor(red: rgb[0] * dim, green: rgb[1] * dim, blue: rgb[2] * dim, alpha: 1)
  }
}

/// A fade to black under the words on a video, so they read on any frame.
final class FadeToBlackView: UIView {
  override class var layerClass: AnyClass { CAGradientLayer.self }

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    (layer as? CAGradientLayer)?.colors = [
      UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.8).cgColor,
    ]
  }

  required init?(coder: NSCoder) { fatalError("Not built from a storyboard") }
}

/// The one-line AdMob ad at the foot of a story: icon, headline, label, action.
class StoryBadgeAdFactory: NSObject, FLTNativeAdFactory {
  func createNativeAd(
    _ nativeAd: NativeAd, customOptions: [AnyHashable: Any]? = nil
  ) -> NativeAdView? {
    AdIdentities.note(nativeAd, options: customOptions)
    let dark = customOptions?["dark"] as? Bool ?? true
    let sponsored = customOptions?["label"] as? String ?? "Sponsored"
    let ink: UIColor = dark ? .white : UIColor(white: 0.1, alpha: 1)

    let view = NativeAdView()
    // Square: a rounded corner cuts the AdChoices mark.
    view.backgroundColor = ink.withAlphaComponent(0.08)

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
