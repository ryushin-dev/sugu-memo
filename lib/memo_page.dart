import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// これより低いとき(横向きでキーボードを開いたときなど)は、書く場所を優先して
/// 広告を隠す。
const _minHeightForBanner = 280.0;

/// 画面の幅に対する 1 ページの幅。隣のページの端を少し見せて、めくれることを伝える。
///
/// 紙の左右の余白は、この残りの半分と [_cardMargin] を合わせて 10px 前後になる。
const _pageFraction = 0.964;

/// 1 ページの中での、紙のまわりの余白。
///
/// 上はステータスバーのすぐ下に寄せる。
const _cardMargin = EdgeInsets.fromLTRB(3, 4, 3, 8);

class MemoPage extends StatefulWidget {
  const MemoPage({
    super.key,
    required this.prefs,
    required this.settings,
    required this.banner,
  });

  final SharedPreferences prefs;
  final AppSettings settings;
  final Widget banner;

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
        // 操作パネルを覆わないよう、その上に出す。
        margin: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          _cardMargin.bottom + panelInsetOf(context) + panelHeight + 8,
        ),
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle(Theme.of(context)),
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              children: [
                Expanded(child: _buildPages()),
                Offstage(
                  offstage: constraints.maxHeight < _minHeightForBanner,
                  child: widget.banner,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 開いている紙の下端に重ねる、ページ位置の表示とツールバー。
  ///
  /// めくる間も動かないが、削除のために紙を持ち上げるときは一緒に上がる。
  Widget _buildPanel(BuildContext context) {
    final inset = panelInsetOf(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        widthFactor: _pageFraction,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxContentWidth),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                _cardMargin.left + inset,
                0,
                _cardMargin.right + inset,
                _cardMargin.bottom + inset,
              ),
              child: AnimatedBuilder(
                animation: _pulled,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, -liftFor(_pulled.value)),
                  child: child,
                ),
                // 文字を大きくする設定でも、操作部分が紙の場所を奪わないようにする。
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: MemoPanel(
                    // 紙の角と中心をそろえる。
                    radius: cardRadius.bottomLeft.x - inset,
                    position: SwipeDeleteStrip(
                      distance: _pulled,
                      canStart: _canSwipeDelete,
                      onDelete: _swipeDelete,
                      child: _buildPosition(),
                    ),
                    toolbar: MemoToolbar(
                      controller: _book.currentMemo.controller,
                      saved: _saved,
                      notice: _notice,
                      onCopy: _copy,
                      onDelete: _book.canDeleteCurrent ? _delete : null,
                      onSearch: _search,
                      onNewPage: _newPage,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// ページ位置の表示。動いている間は、ドットの代わりに細い帯を出す。
  ///
  /// 左端に設定、キーボードが開いている間は右端に閉じるボタンを重ねる。ツールバーの
  /// 列に足すと文字数の場所がなくなるので、空いているこちらに置く。
  Widget _buildPosition() {
    // Scaffold の中ではキーボードの分が差し引かれるため、外側の context で見る。
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        PageIndicator(
          current: _book.current,
          length: _book.pages.length,
          dotsOpacity: ReverseAnimation(_bar),
          onTurn: _turnTo,
        ),
        Padding(
          // 両端のボタンを避ける。片方しかないときも、中央からずらさない。
          padding: const EdgeInsets.fromLTRB(56, 10, 56, 0),
          child: PositionBar(
            pages: _book.pages,
            current: _book.current,
            controller: _pageController,
            opacity: _bar,
          ),
        ),
        Positioned(
          left: toolbarInsetOf(context),
          child: IconButton(
            tooltip: '設定',
            onPressed: () => showSettingsSheet(context, widget.settings),
            icon: const Icon(CupertinoIcons.gear_alt),
          ),
        ),
        if (keyboardOpen)
          Positioned(
            right: toolbarInsetOf(context),
            child: IconButton(
              tooltip: 'キーボードを閉じる',
              onPressed: _closeKeyboard,
              icon: const Icon(Icons.keyboard_hide_outlined),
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

  Widget _buildPages() {
    // 削除の表示が紙の上だけに出て、広告を覆わないようにする。
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                // パネルの上からでも、横になぞればめくれるようにする。
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      // 紙の影が下端で切れないようにする。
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
                    _buildPanel(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 開いている位置から [index] 番目の紙までの隔たり。正面が 0、隣から先は 1。
  ///
  /// 動き出しと止まり際がなめらかになるよう、緩急をつけてある。
  double _distanceTo(int index) => Curves.easeInOutSine.transform(
    (_pagePosition - index).abs().clamp(0.0, 1.0),
  );

  double get _pagePosition => _pageController.position.hasContentDimensions
      ? _pageController.page!
      : _book.current.toDouble();

  Widget _buildPage(BuildContext context, int index) {
    final memo = _book.pages[index];
    final isCurrent = index == _book.current;

    return AnimatedBuilder(
      key: memo.key,
      animation: Listenable.merge([_pageController, _appear, _pulled]),
      builder: (context, child) {
        // 離れたページほど、わずかに小さく薄くする。
        final distance = _distanceTo(index);
        final appear = index == _book.current
            ? Curves.easeOut.transform(_appear.value)
            : 1.0;
        return Opacity(
          opacity: (1 - 0.4 * distance) * appear,
          child: Transform.scale(
            scale: 1 - 0.05 * distance - 0.04 * (1 - appear),
            // 隣のページは手前の端を動かさず、画面の端から見えるようにする。
            alignment: switch (index - _pagePosition) {
              > 0 => Alignment.centerLeft,
              < 0 => Alignment.centerRight,
              _ => Alignment.center,
            },
            child: Transform.translate(
              offset: Offset(
                0,
                index == _book.current ? -liftFor(_pulled.value) : 0,
              ),
              child: child,
            ),
          ),
        );
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          // 端に見えている隣のページは、触れるとめくれる。見えている幅は細いので、
          // 紙のまわりの余白でも受け取る。
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isCurrent ? null : () => _turnTo(index),
            child: Padding(
              padding: _cardMargin,
              child: IgnorePointer(
                ignoring: !isCurrent,
                child: AnimatedBuilder(
                  animation: _pageController,
                  builder: (context, child) => DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: cardRadius,
                      boxShadow: _shadowOf(context, 1 - _distanceTo(index)),
                    ),
                    child: child,
                  ),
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
        ),
      ),
    );
  }

  /// 正面に来た紙ほど浮かび上がらせる影。
  ///
  /// 隣の紙の影は、開いている紙の端を汚すので落とさない。
  List<BoxShadow>? _shadowOf(BuildContext context, double lift) {
    if (Theme.of(context).brightness == Brightness.dark) return null;
    const tint = Color(0xFF5C4522);
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.08 * lift),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
      BoxShadow(
        color: tint.withValues(alpha: 0.03 + 0.04 * lift),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
    ];
  }
}
