// The phone and tablet screens the app is checked on, in points, as the app
// lays them out.
import 'package:flutter/material.dart';
import 'package:in_election/core/widgets/tablet_frame.dart';

/// A screen in points, its status bar, and its bottom inset (the home
/// indicator, or Android's gesture bar or button row).
typedef Screen = ({Size size, double top, double bottom});

const iPhones = <String, Screen>{
  'iPhone SE (2nd, 3rd gen)': (size: Size(375, 667), top: 20, bottom: 0),
  'iPhone 12/13 mini': (size: Size(375, 812), top: 50, bottom: 34),
  'iPhone 11, XR': (size: Size(414, 896), top: 48, bottom: 34),
  'iPhone 12/13/14, 16e, 17e': (size: Size(390, 844), top: 47, bottom: 34),
  'iPhone 14 Pro, 15, 15 Pro, 16': (size: Size(393, 852), top: 59, bottom: 34),
  'iPhone 16 Pro, 17, 17 Pro, 18 Pro': (
    size: Size(402, 874),
    top: 62,
    bottom: 34,
  ),
  'iPhone Air': (size: Size(420, 912), top: 62, bottom: 34),
  'iPhone 12/13 Pro Max, 14 Plus': (size: Size(428, 926), top: 47, bottom: 34),
  'iPhone 14/15 Pro Max, 15/16 Plus': (
    size: Size(430, 932),
    top: 59,
    bottom: 34,
  ),
  'iPhone 16/17/18 Pro Max': (size: Size(440, 956), top: 62, bottom: 34),
  'iPhone Duo, open': (size: Size(466, 678), top: 32, bottom: 20),
  // iPadOS runs this iPhone app in a window of an iPhone's size.
  'iPad 10th gen, Air, mini (iPhone window)': (
    size: Size(375, 667),
    top: 24,
    bottom: 24,
  ),
  'iPad Pro (iPhone window)': (size: Size(402, 874), top: 24, bottom: 24),
};

const androids = <String, Screen>{
  '360x640, buttons': (size: Size(360, 640), top: 24, bottom: 48),
  '360x720, buttons': (size: Size(360, 720), top: 24, bottom: 48),
  '360x740 (Galaxy S8, S9), buttons': (
    size: Size(360, 740),
    top: 24,
    bottom: 48,
  ),
  '360x760, gestures': (size: Size(360, 760), top: 32, bottom: 24),
  '360x780 (Galaxy S2x), gestures': (size: Size(360, 780), top: 32, bottom: 24),
  '360x800 (Galaxy A), buttons': (size: Size(360, 800), top: 32, bottom: 48),
  '344x882 (Galaxy Z Fold, cover)': (size: Size(344, 882), top: 32, bottom: 24),
  '384x854, buttons': (size: Size(384, 854), top: 24, bottom: 48),
  '393x851 (Pixel 5), gestures': (size: Size(393, 851), top: 24, bottom: 24),
  '393x873 (Pixel 7, 8), gestures': (size: Size(393, 873), top: 40, bottom: 24),
  '411x914 (Pixel 6, 7 Pro), gestures': (
    size: Size(411, 914),
    top: 40,
    bottom: 24,
  ),
  '412x892, buttons': (size: Size(412, 892), top: 32, bottom: 48),
  '412x915 (Galaxy S Ultra), gestures': (
    size: Size(412, 915),
    top: 40,
    bottom: 24,
  ),
  '600x960 tablet': (size: Size(600, 960), top: 24, bottom: 48),
  '800x1280 tablet': (size: Size(800, 1280), top: 24, bottom: 48),
  '1280x800 tablet, landscape': (size: Size(1280, 800), top: 24, bottom: 48),
  '673x841 (Galaxy Z Fold, open)': (size: Size(673, 841), top: 32, bottom: 24),
};

/// The page the app gives a tab on [screen]: [TabletFrame]'s column on a
/// wide screen, less the menu and the bottom inset.
Size pageOf(Screen screen) => Size(
  screen.size.width > TabletFrame.maxWidth
      ? TabletFrame.maxWidth
      : screen.size.width,
  screen.size.height - 64 - screen.bottom,
);
