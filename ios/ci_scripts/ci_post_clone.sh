#!/bin/sh

# Xcode Cloud がリポジトリを取得した直後に実行するスクリプト。
# Xcode Cloud には Flutter が入っておらず、Git に含めていない生成ファイル
# (Generated.xcconfig、プラグインの Swift パッケージなど)もないため、ここで用意する。
# 署名は Xcode Cloud が行うので、ここでは扱わない。

set -eu

# 開発で使っている Flutter のバージョン。Flutter を更新したらここも変える。
FLUTTER_VERSION="3.50.4"
FLUTTER_DIR="$HOME/flutter"

# 実行時のカレントディレクトリは ci_scripts なので、リポジトリのルートへ移る。
cd "${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/../..}"

echo "==> Install Flutter $FLUTTER_VERSION"
git clone --depth 1 --branch "$FLUTTER_VERSION" \
  https://github.com/flutter/flutter.git "$FLUTTER_DIR"
export PATH="$FLUTTER_DIR/bin:$PATH"
flutter --version
flutter precache --ios

echo "==> Generate the Xcode configuration"
# Package.resolved を Git に含めていないため、パッケージの自動解決を許可しておく。
defaults write com.apple.dt.Xcode IDEDisableAutomaticPackageResolution -bool NO
defaults write com.apple.dt.Xcode IDEPackageOnlyUseVersionsFromResolvedFile -bool NO
flutter pub get
# --no-codesign がないと、この時点で署名用の証明書を探してしまう。
flutter build ios --config-only --release --no-codesign

cd ios

if [ -f Podfile ]; then
  echo "==> Install CocoaPods dependencies"
  if ! command -v pod > /dev/null; then
    HOMEBREW_NO_AUTO_UPDATE=1 brew install cocoapods
  fi
  pod install
fi

echo "==> Resolve Swift packages"
# このあとの Xcode Cloud のビルドが使う Package.resolved を作る。
xcodebuild -resolvePackageDependencies -workspace Runner.xcworkspace -scheme Runner
resolved="Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved"
if [ ! -f "$resolved" ]; then
  echo "error: $resolved was not generated" >&2
  exit 1
fi

echo "==> Done"
