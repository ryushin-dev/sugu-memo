import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent.dart';

/// UMP(Google User Messaging Platform)と ATT を呼び出す。
class MobileConsentPlatform implements ConsentPlatform {
  const MobileConsentPlatform();

  @override
  Future<void> update() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      done.complete,
      (error) => done.completeError(_describe(error)),
    );
    return done.future;
  }

  @override
  Future<bool> isFormRequired() async =>
      await ConsentInformation.instance.getConsentStatus() ==
      ConsentStatus.required;

  @override
  Future<Future<void> Function()> loadForm() {
    final loaded = Completer<Future<void> Function()>();
    ConsentForm.loadConsentForm(
      (form) => loaded.complete(() => _show(form)),
      (error) => loaded.completeError(_describe(error)),
    );
    return loaded.future;
  }

  Future<void> _show(ConsentForm form) async {
    final dismissed = Completer<FormError?>();
    form.show(dismissed.complete);
    final error = await dismissed.future;
    unawaited(form.dispose());
    if (error != null) throw _describe(error);
  }

  @override
  Future<bool> canRequestAds() => ConsentInformation.instance.canRequestAds();

  @override
  Future<bool> isPrivacyOptionsRequired() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyOptions() async {
    FormError? error;
    await ConsentForm.showPrivacyOptionsForm((result) => error = result);
    if (error case final error?) throw _describe(error);
  }

  @override
  Future<TrackingPermission> trackingPermission() async =>
      _permission(await AppTrackingTransparency.trackingAuthorizationStatus);

  @override
  Future<TrackingPermission> requestTracking() async =>
      _permission(await AppTrackingTransparency.requestTrackingAuthorization());

  TrackingPermission _permission(TrackingStatus status) => switch (status) {
    TrackingStatus.notDetermined => TrackingPermission.undecided,
    TrackingStatus.restricted ||
    TrackingStatus.denied => TrackingPermission.denied,
    TrackingStatus.authorized => TrackingPermission.granted,
    TrackingStatus.notSupported => TrackingPermission.unsupported,
  };

  Exception _describe(FormError error) =>
      Exception('${error.errorCode}: ${error.message}');
}
