import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../theme/login_style.dart';
import 'app_brand.dart';

/// The app's real brand image (`assets/branding/app_icon.png`) rendered inside a
/// rounded tile. Falls back to the procedural [BrandLogo] mark if the asset ever
/// fails to load, so screens never break if the image is swapped/removed.
class AppLogo extends StatelessWidget {
  final double size;
  final double radius;

  const AppLogo({super.key, this.size = 44, double? radius})
    : radius = radius ?? size * 0.24;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/branding/app_icon.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox(
          width: size,
          height: size,
          child: const BrandLogo(showWordmark: false),
        ),
      ),
    );
  }
}

/// Brand image + "InElection" wordmark in a row — used at the top of the
/// onboarding / login screens where the older [BrandLogo] used to sit.
class AppWordmark extends StatelessWidget {
  final double logoSize;
  final Color? textColor;

  const AppWordmark({super.key, this.logoSize = 40, this.textColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppLogo(size: logoSize),
        SizedBox(width: logoSize * 0.32),
        Text(
          kAppName,
          style: GoogleFonts.inter(
            fontSize: logoSize * 0.6,
            fontWeight: FontWeight.w700,
            color: textColor ?? LoginColors.of(context).text,
            letterSpacing: -0.02 * (logoSize * 0.6),
          ),
        ),
      ],
    );
  }
}
