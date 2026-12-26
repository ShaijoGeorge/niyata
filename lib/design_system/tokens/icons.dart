import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Semantic monochrome iconography layer for NIYATA backed by Phosphor Icons.
///
/// Only flat `IconData` styles ([PhosphorIconsLight], [PhosphorIconsRegular],
/// [PhosphorIconsBold], [PhosphorIconsFill]) are used so all constants remain
/// compatible with Flutter's `Icon` widget and `@staticIconProvider`
/// tree-shaking. No screen or component outside this file should import
/// `phosphoricons_flutter` or reference Material `Icons.*` directly.
abstract final class NiyataIcons {
  // Navigation & recessed clock chrome
  static const IconData clock = PhosphorIconsRegular.clock;
  static const IconData clockLight = PhosphorIconsLight.clock;
  static const IconData timer = PhosphorIconsRegular.timer;
  static const IconData timerLight = PhosphorIconsLight.timer;
  static const IconData settings = PhosphorIconsRegular.gearSix;
  static const IconData settingsLight = PhosphorIconsLight.gearSix;
  static const IconData info = PhosphorIconsRegular.info;
  static const IconData infoLight = PhosphorIconsLight.info;
  static const IconData rotate = PhosphorIconsRegular.deviceRotate;
  static const IconData rotateLight = PhosphorIconsLight.deviceRotate;
  static const IconData chevronRight = PhosphorIconsRegular.caretRight;
  static const IconData close = PhosphorIconsRegular.x;
  static const IconData more = PhosphorIconsRegular.dotsThree;
  static const IconData add = PhosphorIconsRegular.plus;
  static const IconData remove = PhosphorIconsRegular.minus;
  static const IconData compass = PhosphorIconsRegular.compass;

  // Actions & status indicators
  static const IconData check = PhosphorIconsBold.check;
  static const IconData checkCircle = PhosphorIconsRegular.checkCircle;
  static const IconData checkCircleFill = PhosphorIconsFill.checkCircle;
  static const IconData circle = PhosphorIconsRegular.circle;
  static const IconData edit = PhosphorIconsRegular.pencilSimple;
  static const IconData delete = PhosphorIconsRegular.trash;
  static const IconData sync = PhosphorIconsRegular.arrowsClockwise;
  static const IconData restore = PhosphorIconsRegular.clockCounterClockwise;
  static const IconData reset = PhosphorIconsRegular.arrowCounterClockwise;
  static const IconData error = PhosphorIconsRegular.warningCircle;
  static const IconData lock = PhosphorIconsFill.lockSimple;
  static const IconData document = PhosphorIconsRegular.fileText;
  static const IconData copy = PhosphorIconsRegular.copy;
  static const IconData share = PhosphorIconsRegular.shareNetwork;

  // Account, sync & membership
  static const IconData user = PhosphorIconsRegular.user;
  static const IconData userCircle = PhosphorIconsRegular.userCircle;
  static const IconData userGear = PhosphorIconsRegular.userGear;
  static const IconData signIn = PhosphorIconsRegular.signIn;
  static const IconData signOut = PhosphorIconsRegular.signOut;
  static const IconData email = PhosphorIconsRegular.envelopeSimple;
  static const IconData cloud = PhosphorIconsRegular.cloud;
  static const IconData shield = PhosphorIconsRegular.shield;
  static const IconData shieldCheck = PhosphorIconsRegular.shieldCheck;
  static const IconData premium = PhosphorIconsRegular.crownSimple;
  static const IconData analytics = PhosphorIconsRegular.chartBar;

  // Appearance, display & focus controls
  static const IconData textFont = PhosphorIconsRegular.textAa;
  static const IconData fontSize = PhosphorIconsRegular.textT;
  static const IconData layout = PhosphorIconsRegular.squaresFour;
  static const IconData palette = PhosphorIconsRegular.palette;
  static const IconData bookmark = PhosphorIconsRegular.bookmarksSimple;
  static const IconData tune = PhosphorIconsRegular.slidersHorizontal;
  static const IconData sun = PhosphorIconsRegular.sun;
  static const IconData moon = PhosphorIconsRegular.moon;
  static const IconData seconds = PhosphorIconsRegular.clockCountdown;
  static const IconData speed = PhosphorIconsRegular.gauge;
  static const IconData calendar = PhosphorIconsRegular.calendarBlank;
  static const IconData dateRange = PhosphorIconsRegular.calendarDots;
  static const IconData eye = PhosphorIconsRegular.eye;
  static const IconData eyeOff = PhosphorIconsRegular.eyeSlash;
  static const IconData breakCup = PhosphorIconsRegular.coffee;
  static const IconData sound = PhosphorIconsRegular.speakerHigh;
  static const IconData vibration = PhosphorIconsRegular.vibrate;
  static const IconData notification = PhosphorIconsRegular.bellRinging;
  static const IconData ongoingNotification = PhosphorIconsRegular.bell;

  // Gestures (onboarding & tutorial guide)
  static const IconData tap = PhosphorIconsRegular.handTap;
  static const IconData doubleTap = PhosphorIconsRegular.cursorClick;
  static const IconData swap = PhosphorIconsRegular.arrowsLeftRight;

  // Feedback & support
  static const IconData feedback = PhosphorIconsRegular.chatCircleText;
  static const IconData bug = PhosphorIconsRegular.bug;
  static const IconData idea = PhosphorIconsRegular.lightbulb;
  static const IconData image = PhosphorIconsRegular.image;
  static const IconData paperclip = PhosphorIconsRegular.paperclip;
  static const IconData send = PhosphorIconsRegular.paperPlaneTilt;
  static const IconData help = PhosphorIconsRegular.question;
}
