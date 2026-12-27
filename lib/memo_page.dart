import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_consent.dart';
import 'app_settings.dart';
import 'match_flash.dart';
import 'memo_book.dart';
import 'memo_card.dart';
import 'memo_panel.dart';
import 'memo_toolbar.dart';
import 'page_drag_layer.dart';
import 'page_indicator.dart';
import 'position_bar.dart';
import 'search_page.dart';
import 'settings_sheet.dart';
import 'swipe_delete.dart';
import 'theme.dart';

/// 入力が止まってから保存するまでの待ち時間。
const saveDelay = Duration(milliseconds: 400);

/// 削除を元に戻せる時間。
const undoDuration = Duration(seconds: 5);

/// 一度でもページをめくったら true。以後、めくり方の案内を出さない。
const swipeTipDoneKey = 'swipe_tip_done';

const _turnDuration = Duration(milliseconds: 380);
const _savedDuration = Duration(milliseconds: 1200);
const _noticeDuration = Duration(milliseconds: 1600);

/// 動きが止まってから、現在位置の帯を消し始めるまでの時間。
const positionBarDuration = Duration(milliseconds: 900);

/// 画面がこれより低いときは、書く場所を優先して広告を隠す。
const _minHeightForBanner = 280.0;

/// めくる間だけ紙と紙の間に見える、台紙の幅。止まっているときは画面の外にある。
const _pageGap = 16.0;

/// めくる範囲の幅に対する 1 ページの幅。
///
/// 範囲を画面より少し広く取り、隣の紙を画面の外で用意しておく。めくり始めが滑らかに
/// なり、＋を押してすぐにキーボードも開ける。
const _pageFraction = 0.96;

class MemoPage extends StatefulWidget {
  const MemoPage({
    super.key,
    required this.prefs,
    required this.settings,
    required this.banner,
    this.consent,
  });

  final SharedPreferences prefs;
  final AppSettings settings;
  final Widget banner;

  /// 広告の同意。必要な地域では、設定から変えられるようにする。
  final AdConsent? consent;

  @override
  State<MemoPage> createState() => _MemoPageState();
}

class _MemoPageState extends State<MemoPage> with TickerProviderStateMixin {
  late final MemoBook _book;
  late final PageController _pageController;
  late final AppLifecycleListener _lifecycle;

  /// 削除や復元でページが入れ替わったときに、現れる動きをつける。
  late final AnimationController _appear;

  /// 現在位置の帯の濃さ。
  late final AnimationController _bar;

  /// ページ位置の帯を上へなぞった距離。紙はこれに合わせて持ち上がる。
  late final AnimationController _pulled;

  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// 表示中の「元に戻す」。
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _undoBar;

  Timer? _saveTimer;
  Timer? _savedTimer;
  Timer? _noticeTimer;
  Timer? _barTimer;
  bool _saved = false;
  String? _notice;
  late bool _showTip;

  /// ボタン操作によるページ送りの途中か。
  bool _turning = false;

  /// ページ送りが止まったら、そのページの入力を始めるか。
  bool _focusOnSettle = false;

  /// 検索語。結果から開いたページが違ったときに、続きから探せるよう残しておく。
  final _query = TextEditingController();

  /// 検索で開いたページと、その中で一致した箇所。
  (Memo, MatchHighlight)? _highlight;

  @override
  void initState() {
    super.initState();
    _book = MemoBook.load(widget.prefs);
    _showTip = !(widget.prefs.getBool(swipeTipDoneKey) ?? false);
    _pageController = PageController(
      initialPage: _book.current,
      viewportFraction: _pageFraction,
    );
    _appear = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
    _bar = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      reverseDuration: const Duration(milliseconds: 420),
    );
    _pulled = AnimationController.unbounded(vsync: this);
    // 待ち時間中にアプリを離れても、最後の入力を失わないようにする。
    _lifecycle = AppLifecycleListener(onInactive: _save, onHide: _save);
    // v1 のデータがあれば、すぐに新しい形式で保存し直す。
    if (widget.prefs.containsKey(legacyMemoKey)) _save();
    // ブラウザでは、触れる前にキーボードを開こうとしない。
    if (!kIsWeb) _book.currentMemo.focusNode.requestFocus();
  }

  @override
  void dispose() {
    _save();
    _savedTimer?.cancel();
    _noticeTimer?.cancel();
    _barTimer?.cancel();
    _lifecycle.dispose();
    _appear.dispose();
    _bar.dispose();
    _pulled.dispose();
    _pageController.dispose();
    _query.dispose();
    _book.dispose();
    super.dispose();
  }

  // ---- 保存 ----

  void _onChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, () => _save(showCheck: true));
    if (_book.updateTail()) setState(() {});
  }

  void _save({bool showCheck = false}) {
    _saveTimer?.cancel();
    unawaited(
      _book.save().then((saved) {
        if (!saved || !showCheck || !mounted) return;
        setState(() => _saved = true);
        _savedTimer?.cancel();
        _savedTimer = Timer(
          _savedDuration,
          () => setState(() => _saved = false),
        );
      }),
    );
  }

  // ---- ページ送り ----

  bool get _editing => _book.pages.any((memo) => memo.focusNode.hasFocus);

  void _onPageChanged(int index) {
    if (index == _book.current) return;
    final editing = _editing;
    setState(() {
      _book.current = index;
      _showTip = false;
      _highlight = null;
    });
    widget.prefs.setBool(swipeTipDoneKey, true).ignore();
    if (_turning) return;
    unawaited(HapticFeedback.selectionClick());
    // 書いている途中でめくったら、キーボードを開いたまま続きを書けるようにする。
    if (editing) _book.currentMemo.focusNode.requestFocus();
  }

  bool _onPageScroll(ScrollNotification notification) {
    if (_book.pages.length > 1) _updateBar(notification, moved: true);
    if (notification is ScrollEndNotification) {
      // 通知の途中で位置を動かさないよう、処理が終わってから片付ける。
      scheduleMicrotask(_settle);
    }
    return false;
  }

  void _onMemoScroll(ScrollNotification notification) {
    // 1 画面に収まるメモでは、動いても位置は変わらない。
    if (notification.metrics.maxScrollExtent <= 0) return;
    // 入力に合わせて自動で送られるときは、書くじゃまをしないよう出さない。
    _updateBar(notification, moved: false);
  }

  /// 動いている間だけ現在位置の帯を出す。
  ///
  /// [moved] が false なら、指やホイールで動かし始めたときだけ出す。
  void _updateBar(ScrollNotification notification, {required bool moved}) {
    switch (notification) {
      case UserScrollNotification(:final direction)
          when direction != ScrollDirection.idle:
      case ScrollUpdateNotification() when moved:
        _barTimer?.cancel();
        if (!_bar.isForwardOrCompleted) _bar.forward();
      case ScrollEndNotification():
        _hideBarLater();
    }
  }

  void _hideBarLater() {
    _barTimer?.cancel();
    _barTimer = Timer(positionBarDuration, _bar.reverse);
  }

  /// ページ送りが止まったときの後始末。
  void _settle() {
    if (!mounted || !_pageController.hasClients) return;
    final page = _pageController.page!;
    if (_pageController.position.isScrollingNotifier.value ||
        (page - page.round()).abs() > 0.01) {
      return;
    }
    if (_book.tidy()) {
      setState(() {});
      _syncPosition();
    }
    final memo = _book.currentMemo;
    final startNewPage = !kIsWeb && _book.current == _book.pages.length - 1;
    if (!memo.focusNode.hasFocus &&
        (_focusOnSettle || startNewPage || _editing)) {
      memo.focusNode.requestFocus();
    }
    _focusOnSettle = false;
    _save();
  }

  /// ページの増減でずれた表示位置を、開いているページに合わせる。
  void _syncPosition() {
    if (_pageController.page != _book.current) {
      _pageController.jumpToPage(_book.current);
    }
  }

  void _turnBy(int step) {
    final index = _book.current + step;
    if (index >= 0 && index < _book.pages.length) unawaited(_turnTo(index));
  }

  Future<void> _turnTo(int index) async {
    _turning = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      await _pageController.animateToPage(
        index,
        duration: _turnDuration,
        curve: Curves.easeOutCubic,
      );
    }
    _turning = false;
  }

  // ---- ツールバー ----

  void _newPage() {
    final last = _book.pages.length - 1;
    final focusNode = _book.pages[last].focusNode;
    // まだ画面にない離れたページは、たどり着いてから入力を始める。
    if (focusNode.context != null) {
      focusNode.requestFocus();
    } else {
      _focusOnSettle = true;
    }
    if (_book.current != last) unawaited(_turnTo(last));
  }

  Future<void> _search() async {
    final origin = _book.currentMemo;
    final texts = [for (final memo in _book.pages) memo.text];
    // 前の検索語が残っていれば、そのまま打って置き換えられるようにする。
    _query.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _query.text.length,
    );
    final hit = await showSearchPage(context, texts: texts, query: _query);
    if (!mounted) return;
    if (hit == null) {
      _query.clear();
      return;
    }

    // 見つけた箇所をまず読めるよう、キーボードは開かない。
    origin.focusNode.unfocus();
    final memo = _book.pages[hit.index];
    if (hit.index != _book.current) {
      _turning = true;
      _pageController.jumpToPage(hit.index);
      _turning = false;
    }
    setState(() => _highlight = (memo, MatchHighlight(memo.text, hit.matches)));
  }

  void _closeKeyboard() {
    // めくっている途中では、前のページに入力欄のフォーカスが残っていることがある。
    for (final memo in _book.pages) {
      if (memo.focusNode.hasFocus) memo.focusNode.unfocus();
    }
    _focusOnSettle = false;
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _book.currentMemo.text));
      _showNotice('コピーしました');
    } catch (error) {
      debugPrint('Copy failed: $error');
      _showNotice('コピーできませんでした');
    }
  }

  void _showNotice(String message) {
    if (!mounted) return;
    setState(() => _notice = message);
    _noticeTimer?.cancel();
    _noticeTimer = Timer(_noticeDuration, () => setState(() => _notice = null));
  }

  /// 帯をなぞって削除できるのは、めくり終わっているときだけ。
  bool _canSwipeDelete() =>
      _pageController.hasClients &&
      !_pageController.position.isScrollingNotifier.value &&
      _book.canDeleteCurrent;

  Future<void> _swipeDelete() async {
    final memo = _book.currentMemo;
    // 確認を出すとキーボードが閉じるので、書いている途中だったかを先に見ておく。
    final editing = _editing;
    final confirmed = await confirmDelete(context, memo.text);
    if (!mounted) return;
    if (confirmed && identical(memo, _book.currentMemo)) {
      _delete(editing: editing);
    } else {
      snapBack(_pulled);
    }
  }

  void _delete({bool? editing}) {
    _replacePages(_book.deleteCurrent, editing: editing);
    if (_book.deletedCount == 0) return;

    final count = _book.deletedCount;
    final messenger = _messengerKey.currentState!..removeCurrentSnackBar();
    final undoBar = _undoBar = messenger.showSnackBar(
      SnackBar(
        content: Text(count == 1 ? 'ページを削除しました' : '$countページを削除しました'),
        duration: undoDuration,
        // 操作ボタンがあると既定では消えないため、時間で閉じるよう指定する。
        persist: false,
        action: SnackBarAction(label: '元に戻す', onPressed: _undoDelete),
      ),
    );
    unawaited(
      undoBar.closed.then((_) {
        // 続けて削除したときは、新しい表示が前のページもまとめて引き継ぐ。
        if (mounted && identical(_undoBar, undoBar)) _book.forgetDeleted();
      }),
    );
  }

  void _undoDelete() {
    _undoBar = null;
    _replacePages(_book.restoreDeleted);
  }

  /// 開いているページが入れ替わる変更を行い、表示と保存に反映する。
  void _replacePages(VoidCallback change, {bool? editing}) {
    editing ??= _editing;
    // 持ち上げた紙はもうないので、次の紙は元の位置に出す。
    _pulled.value = 0;
    setState(() {
      change();
      _highlight = null;
    });
    _syncPosition();
    // スクロールの途中で紙が外れると、止まった通知が届かない。
    _hideBarLater();
    if (editing) _book.currentMemo.focusNode.requestFocus();
    if (!MediaQuery.disableAnimationsOf(context)) _appear.forward(from: 0);
    _save();
  }

  // ---- 表示 ----

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paper = theme.colorScheme.surfaceContainerLowest;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle(theme, paper),
      child: Scaffold(
        backgroundColor: paper,
        // キーボードの分は、広告の場所と合わせて下で空ける。
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final keyboard = MediaQuery.viewInsetsOf(context).bottom;
            return Column(
              children: [
                Expanded(
                  // 下端の余白とキーボードは、この外側で避けている。
                  child: MediaQuery.removeViewInsets(
                    context: context,
                    removeBottom: true,
                    child: Builder(
                      builder: (context) => MediaQuery.removePadding(
                        context: context,
                        removeBottom: true,
                        child: Builder(
                          builder: (context) =>
                              _buildPages(context, keyboardOpen: keyboard > 0),
                        ),
                      ),
                    ),
                  ),
                ),
                // 広告の場所にキーボードを重ねる。高さを足し引きしないので、開け閉めの
                // 途中で広告を出し入れしても、ピルが跳ねない。
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: keyboard),
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: 1,
                      child: Offstage(
                        offstage: constraints.maxHeight < _minHeightForBanner,
                        child: Visibility(
                          visible: keyboard == 0,
                          // 読み込んだ広告と高さは残し、見た目と反応だけを止める。
                          maintainState: true,
                          maintainAnimation: true,
                          maintainSize: true,
                          child: widget.banner,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 本文の下端に浮かべるピル。まわりの余白も含めて、上へなぞると削除に進む。
  ///
  /// めくる間も動かないが、削除のために紙を持ち上げるときは一緒に上がる。
  Widget _buildDock({required bool keyboardOpen}) {
    final margin = pillMarginFor(MediaQuery.sizeOf(context).width);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxPillWidth + margin.horizontal),
        child: AnimatedBuilder(
          animation: _pulled,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -liftFor(_pulled.value)),
            child: child,
          ),
          child: SwipeDeleteStrip(
            distance: _pulled,
            canStart: _canSwipeDelete,
            onDelete: _swipeDelete,
            child: Padding(
              padding: margin,
              // 文字を大きくする設定でも、細い 1 段に収める。
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.4,
                child: MemoPanel(
                  child: MemoToolbar(
                    controller: _book.currentMemo.controller,
                    saved: _saved,
                    notice: _notice,
                    position: _buildPosition(),
                    onCopy: _copy,
                    onDelete: _book.canDeleteCurrent ? _delete : null,
                    onSearch: _search,
                    onSettings: () => showSettingsSheet(
                      context,
                      widget.settings,
                      consent: widget.consent,
                    ),
                    onNewPage: _newPage,
                    onCloseKeyboard: keyboardOpen ? _closeKeyboard : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// ページ位置の表示。動いている間は、数字の下に細い帯を添える。
  Widget _buildPosition() {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageIndicator(
          current: _book.current,
          length: _book.pages.length,
          onTurn: _turnTo,
        ),
        Positioned(
          left: 6,
          right: 6,
          // 数字は出したままなので、重ならないよう下端に寄せる。
          bottom: 4,
          child: PositionBar(
            pages: _book.pages,
            current: _book.current,
            controller: _pageController,
            opacity: _bar,
          ),
        ),
      ],
    );
  }

  /// 空のページに添える案内。
  String? _tipFor(int index) {
    // 最後のメモの先へめくった紙が、新しいページだと分かるようにする。
    if (index > 0 && index == _book.pages.length - 1) return '新しいページ';
    return _showTip ? '書いたら、左へスワイプで新しいページ' : null;
  }

  Widget _buildPages(BuildContext context, {required bool keyboardOpen}) {
    final theme = Theme.of(context);
    // 削除の表示は、ピルを覆わないようその上に出し、タブレットではピルと幅を揃える。
    // 出している間に画面の向きが変わっても合うよう、余白は表示側でなくここで決める。
    // 低い画面では、大きな文字で折り返すとピルに重なるため、幅いっぱいに使う。
    final screen = MediaQuery.sizeOf(context);
    final side = screen.shortestSide < 600
        ? 20.0
        : (screen.width - maxPillWidth) / 2;
    final snackBarTheme = theme.snackBarTheme.copyWith(
      insetPadding: EdgeInsets.fromLTRB(side, 0, side, dockHeight + 4),
    );
    // 削除の表示が本文の上だけに出て、広告を覆わないようにする。
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Theme(
        data: theme.copyWith(snackBarTheme: snackBarTheme),
        child: Scaffold(
          // 紙の外に見える台紙。止まっている間は紙で隠れている。
          backgroundColor: theme.colorScheme.surface,
          resizeToAvoidBottomInset: false,
          primary: false,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 紙の裏に置き、持ち上げた分だけ見えるようにする。
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: SwipeDeleteHint(distance: _pulled),
                ),
              ),
              NotificationListener<ScrollNotification>(
                onNotification: _onPageScroll,
                child: PageDragLayer(
                  controller: _pageController,
                  onWheelTurn: _turnBy,
                  // ピルの上からでも、横になぞればめくれるようにする。
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width =
                              (constraints.maxWidth + _pageGap) / _pageFraction;
                          return OverflowBox(
                            minWidth: width,
                            maxWidth: width,
                            child: PageView.builder(
                              // 持ち上げた紙が上端で切れないようにする。
                              clipBehavior: Clip.none,
                              controller: _pageController,
                              onPageChanged: _onPageChanged,
                              itemCount: _book.pages.length,
                              findChildIndexCallback: (key) {
                                final index = _book.pages.indexWhere(
                                  (memo) => memo.key == key,
                                );
                                return index < 0 ? null : index;
                              },
                              itemBuilder: _buildPage,
                            ),
                          );
                        },
                      ),
                      _buildDock(keyboardOpen: keyboardOpen),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context, int index) {
    final memo = _book.pages[index];
    final isCurrent = index == _book.current;
    final safe = MediaQuery.paddingOf(context);

    return AnimatedBuilder(
      key: memo.key,
      animation: Listenable.merge([_appear, _pulled]),
      builder: (context, child) => Opacity(
        opacity: isCurrent ? Curves.easeOut.transform(_appear.value) : 1,
        child: Transform.translate(
          offset: Offset(0, isCurrent ? -liftFor(_pulled.value) : 0),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _pageGap / 2),
        // 紙はステータスバーの後ろまで敷き、本文はそのすぐ下から始める。
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          child: Padding(
            padding: EdgeInsets.fromLTRB(safe.left, safe.top, safe.right, 0),
            child: IgnorePointer(
              ignoring: !isCurrent,
              child: MemoCard(
                memo: memo,
                tip: _tipFor(index),
                onChanged: _onChanged,
                onScroll: _onMemoScroll,
                highlight: switch (_highlight) {
                  (final found, final highlight) when found == memo =>
                    highlight,
                  _ => null,
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
