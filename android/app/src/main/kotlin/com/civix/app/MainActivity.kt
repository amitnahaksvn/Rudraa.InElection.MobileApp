package com.civix.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin
import io.flutter.plugins.googlemobileads.NativeAdFactory

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine, "feedStory", FeedStoryAdFactory(this),
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine, "storyBadge", StoryBadgeAdFactory(this),
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "civix/ads")
            .setMethodCallHandler { call, result ->
                if (call.method == "identity") {
                    result.success((call.arguments as? String)?.let { adIdentities.remove(it) })
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "feedStory")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "storyBadge")
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

/**
 * What each loaded ad says, kept until Dart asks. AdMob gives no id to tell
 * ads apart by, so the advertiser and headline stand for one.
 */
private val adIdentities = mutableMapOf<String, String>()

private fun noteIdentity(nativeAd: NativeAd, options: MutableMap<String, Any>?) {
    val key = options?.get("key") as? String ?: return
    adIdentities[key] = listOfNotNull(nativeAd.advertiser, nativeAd.headline).joinToString(" | ")
}

/**
 * An AdMob native ad as a whole page of the feed. A video fills it, with its
 * words over the foot. A picture is shown whole, at its own shape, on a
 * background of its edge colour, with the words and a wide button under it.
 */
class FeedStoryAdFactory(private val context: Context) :
    NativeAdFactory {

    private fun dp(v: Int) = (v * context.resources.displayMetrics.density).toInt()

    private fun text(value: String?, size: Float, color: Int, lines: Int) =
        TextView(context).apply {
            text = value
            textSize = size
            setTextColor(color)
            maxLines = lines
            ellipsize = TextUtils.TruncateAt.END
            setPadding(0, 0, 0, dp(9))
        }

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?,
    ): NativeAdView {
        noteIdentity(nativeAd, customOptions)
        val sponsored = customOptions?.get("label") as? String ?: "Sponsored"
        return if (nativeAd.mediaContent?.hasVideoContent() == true) {
            fullPageVideo(nativeAd, sponsored)
        } else {
            fullPagePicture(nativeAd, sponsored)
        }
    }

    private fun fullPagePicture(nativeAd: NativeAd, sponsored: String): NativeAdView {
        fun label(value: String?, size: Float, alpha: Int, lines: Int) =
            text(value, size, Color.argb(alpha, 255, 255, 255), lines).apply {
                setPadding(0, 0, 0, 0)
                visibility = if (value == null) View.GONE else View.VISIBLE
            }

        fun pill(color: Int, radius: Int) = GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
        }

        val media = MediaView(context)
        val chip = label(sponsored, 12f, 255, 1).apply {
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(10), dp(4), dp(10), dp(4))
            background = pill(Color.argb(41, 255, 255, 255), 12)
        }
        val icon = ImageView(context).apply {
            setImageDrawable(nativeAd.icon?.drawable)
            scaleType = ImageView.ScaleType.CENTER_CROP
            background = pill(Color.TRANSPARENT, 13)
            clipToOutline = true
            visibility = if (nativeAd.icon == null) View.GONE else View.VISIBLE
        }
        val headline = label(nativeAd.headline, 21f, 255, 2).apply {
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
        val advertiser = label(nativeAd.advertiser, 13f, 191, 1)
        val stars = label(nativeAd.starRating?.let { "★ %.1f".format(it) }, 13f, 191, 1)
        val price = label(nativeAd.price, 13f, 191, 1)
        val store = label(nativeAd.store, 13f, 191, 1)
        val body = label(nativeAd.body, 15f, 230, 4)
        val action = label(nativeAd.callToAction, 17f, 255, 1).apply {
            setTextColor(Color.rgb(1, 42, 64))
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = pill(Color.rgb(59, 201, 219), 26)
        }

        val facts = LinearLayout(context).apply {
            setPadding(0, dp(6), 0, 0)
            for (fact in listOf(advertiser, stars, price, store)) {
                addView(fact, LinearLayout.LayoutParams(-2, -2).apply { marginEnd = dp(10) })
            }
        }
        val title = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(headline)
            addView(facts)
        }
        val row = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            addView(icon, LinearLayout.LayoutParams(dp(56), dp(56)).apply { marginEnd = dp(14) })
            addView(title, LinearLayout.LayoutParams(0, -2, 1f))
        }
        val words = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), 0, dp(20), 0)
            addView(row)
            addView(body, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(16) })
            addView(action, LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(16) })
        }

        // The media view takes only the picture's own shape of its room, so
        // the plain background around it is not part of the ad's tap.
        val room = ShapedBox(context, nativeAd.mediaContent?.aspectRatio ?: 0f).apply {
            addView(media, FrameLayout.LayoutParams(-1, -1, Gravity.CENTER))
        }
        val picture = nativeAd.mediaContent?.mainImage
            ?: nativeAd.images.firstOrNull()?.drawable
        val page = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(picture?.let(::pageColor) ?: Color.rgb(1, 42, 64))
            // The bottom gap clears the app's summary button, which reaches
            // 15dp into the page.
            setPadding(0, dp(14), 0, dp(32))
            addView(chip, LinearLayout.LayoutParams(-2, -2).apply { marginStart = dp(20) })
            addView(
                room,
                LinearLayout.LayoutParams(-1, 0, 1f).apply {
                    topMargin = dp(12)
                    bottomMargin = dp(20)
                },
            )
            addView(words)
        }

        return NativeAdView(context).apply {
            addView(page, -1, -1)
            mediaView = media
            iconView = icon
            headlineView = headline
            advertiserView = advertiser
            starRatingView = stars
            priceView = price
            storeView = store
            bodyView = body
            callToActionView = action
            setNativeAd(nativeAd)
        }
    }

    /** The video fills the page; headline, attribution and button lie on it. */
    private fun fullPageVideo(nativeAd: NativeAd, sponsored: String): NativeAdView {
        val media = MediaView(context)
        val headline = text(nativeAd.headline, 18f, Color.WHITE, 2).apply {
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
        val attribution = text(
            listOfNotNull(nativeAd.advertiser, sponsored).joinToString(" · "),
            11.5f, Color.argb(204, 255, 255, 255), 1,
        )
        val action = text(nativeAd.callToAction, 15f, Color.rgb(1, 42, 64), 1).apply {
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minHeight = dp(44)
            setPadding(dp(16), 0, dp(16), 0)
            background = GradientDrawable().apply {
                setColor(Color.rgb(59, 201, 219))
                cornerRadius = dp(22).toFloat()
            }
            visibility = if (nativeAd.callToAction == null) View.GONE else View.VISIBLE
        }

        val words = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            // The bottom gap clears the app's summary button, which reaches
            // 15dp into the page.
            setPadding(dp(20), dp(56), dp(20), dp(24))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.TRANSPARENT, Color.argb(204, 0, 0, 0)),
            )
            addView(headline)
            addView(attribution)
            addView(action, LinearLayout.LayoutParams(-1, -2))
        }

        val page = FrameLayout(context).apply {
            setBackgroundColor(Color.BLACK)
            addView(media, FrameLayout.LayoutParams(-1, -1))
            addView(words, FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM))
        }

        return NativeAdView(context).apply {
            addView(page, -1, -1)
            mediaView = media
            headlineView = headline
            advertiserView = attribution
            callToActionView = action
            setNativeAd(nativeAd)
        }
    }
}

/** Holds its child at [ratio] (width to height) in the middle of its room. */
private class ShapedBox(context: Context, private val ratio: Float) : FrameLayout(context) {
    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = MeasureSpec.getSize(widthMeasureSpec)
        val room = MeasureSpec.getSize(heightMeasureSpec)
        val height = if (ratio > 0f) minOf((width / ratio).toInt(), room) else room
        val across = if (ratio > 0f) minOf((height * ratio).toInt(), width) else width
        getChildAt(0)?.measure(
            MeasureSpec.makeMeasureSpec(across, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY),
        )
        setMeasuredDimension(width, room)
    }
}

/**
 * The colour round the picture's edge, darkened until white words read on it.
 * The middle value of the edge's pixels, so a logo or a hand reaching the edge
 * does not tint it.
 */
private fun pageColor(picture: Drawable): Int {
    val side = 16
    val bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
    // The media view draws this same drawable: its bounds are put back.
    val bounds = Rect(picture.bounds)
    picture.setBounds(0, 0, side, side)
    picture.draw(Canvas(bitmap))
    picture.bounds = bounds
    val edge = buildList {
        for (i in 0 until side) {
            add(bitmap.getPixel(i, 0))
            add(bitmap.getPixel(i, side - 1))
            add(bitmap.getPixel(0, i))
            add(bitmap.getPixel(side - 1, i))
        }
    }
    bitmap.recycle()
    fun middle(channel: (Int) -> Int) = edge.map(channel).sorted()[edge.size / 2]
    val red = middle(Color::red)
    val green = middle(Color::green)
    val blue = middle(Color::blue)
    val brightness = (0.299f * red + 0.587f * green + 0.114f * blue) / 255f
    val dim = minOf(1f, 0.3f / maxOf(brightness, 0.001f))
    return Color.rgb((red * dim).toInt(), (green * dim).toInt(), (blue * dim).toInt())
}

/** The one-line AdMob ad at the foot of a story. */
class StoryBadgeAdFactory(private val context: Context) :
    NativeAdFactory {

    private fun dp(v: Int) = (v * context.resources.displayMetrics.density).toInt()

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?,
    ): NativeAdView {
        noteIdentity(nativeAd, customOptions)
        val dark = customOptions?.get("dark") as? Boolean ?: true
        val sponsored = customOptions?.get("label") as? String ?: "Sponsored"
        val ink = if (dark) Color.WHITE else Color.rgb(26, 26, 26)
        fun faded(alpha: Int) = (ink and 0x00FFFFFF) or (alpha shl 24)

        fun line(value: String?, size: Float, color: Int) = TextView(context).apply {
            text = value
            textSize = size
            setTextColor(color)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }

        val icon = ImageView(context).apply {
            setImageDrawable(nativeAd.icon?.drawable)
            visibility = if (nativeAd.icon == null) ImageView.GONE else ImageView.VISIBLE
        }
        val headline = line(nativeAd.headline, 12.5f, ink).apply {
            typeface = Typeface.DEFAULT_BOLD
        }
        val detail = line(
            listOfNotNull(sponsored, nativeAd.advertiser ?: nativeAd.body).joinToString(" · "),
            10.5f, faded(0xB3),
        )
        val action = line(
            nativeAd.callToAction, 12f,
            if (dark) Color.rgb(59, 201, 219) else Color.rgb(5, 115, 140),
        ).apply { typeface = Typeface.DEFAULT_BOLD }

        val words = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), 0, dp(10), 0)
            addView(headline)
            addView(detail)
        }
        val row = LinearLayout(context).apply {
            gravity = Gravity.CENTER_VERTICAL
            // Room on the right for the AdChoices mark.
            setPadding(dp(10), 0, dp(22), 0)
            // Square: the AdChoices mark is in the top corner.
            setBackgroundColor(faded(0x14))
            addView(icon, LinearLayout.LayoutParams(dp(40), dp(40)))
            addView(words, LinearLayout.LayoutParams(0, -2, 1f))
            addView(action)
        }

        return NativeAdView(context).apply {
            addView(row, -1, -1)
            iconView = icon
            headlineView = headline
            bodyView = detail
            callToActionView = action
            setNativeAd(nativeAd)
        }
    }
}
