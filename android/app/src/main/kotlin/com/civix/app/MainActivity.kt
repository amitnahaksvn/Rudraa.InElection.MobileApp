package com.civix.app

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.view.Gravity
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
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
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "feedStory")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "storyBadge")
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

/** An AdMob native ad drawn like a story of the feed. */
class FeedStoryAdFactory(private val context: Context) :
    NativeAdFactory {

    private fun dp(v: Int) = (v * context.resources.displayMetrics.density).toInt()

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?,
    ): NativeAdView {
        val dark = customOptions?.get("dark") as? Boolean ?: true
        val sponsored = customOptions?.get("label") as? String ?: "Sponsored"
        val ink = if (dark) Color.WHITE else Color.rgb(26, 26, 26)

        fun text(value: String?, size: Float, color: Int, lines: Int) = TextView(context).apply {
            text = value
            textSize = size
            setTextColor(color)
            maxLines = lines
            ellipsize = TextUtils.TruncateAt.END
            setPadding(0, 0, 0, dp(9))
        }

        val media = MediaView(context)
        val headline = text(nativeAd.headline, 18f, ink, 2).apply {
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
        val attribution = text(
            listOfNotNull(nativeAd.advertiser, sponsored).joinToString(" · "),
            11.5f, (ink and 0x00FFFFFF) or (0xB3 shl 24), 1,
        )
        val body = text(nativeAd.body, 15f, ink, 6)
        val action = text(
            nativeAd.callToAction?.let { "$it  ›" }, 14f,
            if (dark) Color.rgb(59, 201, 219) else Color.rgb(5, 115, 140), 1,
        ).apply {
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER_VERTICAL
            minHeight = dp(44)
        }

        val panel = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(16), dp(20), dp(16))
            background = GradientDrawable().apply {
                setColor(if (dark) Color.argb(179, 1, 42, 64) else Color.argb(204, 255, 255, 255))
                val r = dp(26).toFloat()
                cornerRadii = floatArrayOf(r, r, r, r, 0f, 0f, 0f, 0f)
            }
            addView(headline)
            addView(attribution)
            addView(body, LinearLayout.LayoutParams(-1, 0, 1f))
            addView(action)
        }

        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(media, LinearLayout.LayoutParams(-1, 0, 0.4f))
            addView(panel, LinearLayout.LayoutParams(-1, 0, 0.6f))
        }

        return NativeAdView(context).apply {
            addView(column, -1, -1)
            mediaView = media
            headlineView = headline
            advertiserView = attribution
            bodyView = body
            callToActionView = action
            setNativeAd(nativeAd)
        }
    }
}

/** The one-line AdMob ad at the foot of a story. */
class StoryBadgeAdFactory(private val context: Context) :
    NativeAdFactory {

    private fun dp(v: Int) = (v * context.resources.displayMetrics.density).toInt()

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?,
    ): NativeAdView {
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
            background = GradientDrawable().apply {
                setColor(faded(0x14))
                cornerRadius = dp(12).toFloat()
            }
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
