import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'match_flash.dart';
import 'memo_book.dart';
import 'memo_panel.dart';
import 'theme.dart';

/// 下向きにこの距離だけなぞったら、キーボードを閉じる。
const _dismissDistance = 48.0;

/// 検索で開いたとき、一致した箇所に印を出しておく時間。
const _flashDuration = Duration(milliseconds: 2400);

/// 本文の左右と上の余白。
const _sidePadding = 36.0;
const _narrowSidePadding = 28.0;
const _topPadding = 18.0;

/// 本文の最後の行と、ピルの余白との間。
const _bottomGap = 6.0;

/// 1 ページ分の本文。全面が入力欄になっている。紙の色は、敷く側で塗る。
class MemoCard extends StatefulWidget {
  const MemoCard({
    super.key,
    required this.memo,
    required this.tip,
    required this.onChanged,
    required this.onScroll,
    this.highlight,
  });

  final Memo memo;

  /// 空のページで、ヒント文の下に添える案内。
  final String? tip;
  final VoidCallback onChanged;

  /// 本文が縦にスクロールしたときの通知。
  final ValueChanged<ScrollNotification> onScroll;

  /// 渡されると、その箇所が見える位置まで送り、しばらく印を出す。
  final MatchHighlight? highlight;

  @override
  State<MemoCard> createState() => _MemoCardState();
}

class _MemoCardState extends State<MemoCard>
    with SingleTickerProviderStateMixin {
  double _pulled = 0;

  ScrollController get _scrollController => widget.memo.scrollController;
  late final _flash = AnimationController(
    vsync: this,
    duration: _flashDuration,
    value: 1,
  );

  /// しばらくはっきり見せてから、ゆっくり消す。
  late final Animation<double> _flashOpacity = ReverseAnimation(
    CurvedAnimation(
      parent: _flash,
      curve: const Interval(0.6, 1, curve: Curves.easeInOut),
    ),
  );

  @override
  void initState() {
    super.initState();
    _startFlash();
  }

  @override
  void didUpdateWidget(MemoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.highlight, oldWidget.highlight)) _startFlash();
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  void _startFlash() {
    final highlight = widget.highlight;
    if (highlight == null) return;
    // 文字の位置は、配置が終わらないと分からない。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(widget.highlight, highlight)) return;
      _reveal(highlight.ranges.first);
      _flash.forward(from: 0);
    });
  }

  /// 画面の外にある [range] を、上から 3 分の 1 ほどの位置まで送る。
  void _reveal(TextRange range) {
    final editable = _findEditable()?.$1;
    if (editable == null || !_scrollController.hasClients) return;
    final boxes = editable.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty) return;
    final box = boxes.first;
    final height = editable.size.height;
    if (box.top >= 0 && box.bottom <= height) return;
    final position = _scrollController.position;
    position.jumpTo(
      (position.pixels + box.top - height / 3).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }

  (RenderEditable, Offset)? _findEditable() {
    final card = context.findRenderObject();
    RenderEditable? editable;
    void visit(RenderObject child) {
      if (editable != null) return;
      if (child is RenderEditable) {
        editable = child;
      } else {
        child.visitChildren(visit);
      }
    }

    card?.visitChildren(visit);
    final found = editable;
    if (found == null || !found.hasSize) return null;
    return (found, found.localToGlobal(Offset.zero, ancestor: card));
  }

  /// 指を下へ動かした分を足していき、十分なぞったらキーボードを閉じる。
  void _pull(double? delta) {
    _pulled = math.max(0, _pulled + (delta ?? 0));
    if (_pulled > _dismissDistance) widget.memo.focusNode.unfocus();
  }

  bool _onScroll(ScrollNotification notification) {
    switch (notification) {
      case ScrollStartNotification():
        _pulled = 0;
      case ScrollUpdateNotification(:final dragDetails?):
      case OverscrollNotification(:final dragDetails?):
        _pull(dragDetails.primaryDelta);
    }
    widget.onScroll(notification);
    // ページ送りの検知に、入力欄の縦スクロールを混ぜない。
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final paper = colors.surfaceContainerLowest;
    final style = TextStyle(
      fontSize: 17,
      // 純正メモに近い広さ。キーボードを開いても 14 行ほど見える(390x844 のとき)。
      height: 1.5,
      leadingDistribution: TextLeadingDistribution.even,
      // テーマの字間(0.5)を引き継がず、書体そのままの詰まり方にする。
      letterSpacing: 0,
      color: colors.onSurface,
    );

    // 広い画面では、余白を足して読みやすい行の長さに収める。余白に触れても書ける。
    final width = MediaQuery.sizeOf(context).width;
    final side =
        (isNarrow(width) ? _narrowSidePadding : _sidePadding) +
        math.max(0.0, (width - maxContentWidth) / 2);
    const bottom = dockHeight + _bottomGap;
    final padding = EdgeInsets.fromLTRB(side, _topPadding, side, bottom);

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: MatchFlashPainter(
              highlight: widget.highlight,
              controller: widget.memo.controller,
              opacity: _flashOpacity,
              color: matchColor(colors),
              findEditable: _findEditable,
              scrollController: _scrollController,
            ),
          ),
          // 入力欄がスクロールとして扱うのは文字のある範囲だけ。余白はここで受け取る。
          GestureDetector(
            excludeFromSemantics: true,
            onVerticalDragStart: (_) => _pulled = 0,
            onVerticalDragUpdate: (details) => _pull(details.primaryDelta),
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: TextField(
                controller: widget.memo.controller,
                focusNode: widget.memo.focusNode,
                onChanged: (_) => widget.onChanged(),
                // ツールバーなどに触れてもキーボードを閉じない(Web の既定では閉じる)。
                onTapOutside: (_) {},
                // スクロールの範囲はピルの手前で終わるので、末尾の行もカーソルも隠れない。
                // 切り抜かずに描いて、送る途中の文字をピルの後ろまで見せる。
                clipBehavior: Clip.none,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                scrollController: _scrollController,
                // 1 画面に収まるメモでも、文字の上をなぞってキーボードを閉じられるようにする。
                scrollPhysics: const AlwaysScrollableScrollPhysics(),
                cursorRadius: const Radius.circular(1),
                // 行間まで伸ばさず、文字の高さに合わせる。
                cursorHeight: MediaQuery.textScalerOf(context).scale(21),
                style: style,
                decoration: InputDecoration(
                  hintText: 'ここにメモ',
                  hintStyle: TextStyle(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                  border: InputBorder.none,
                  contentPadding: padding,
                ),
              ),
            ),
          ),
          if (widget.tip case final tip?)
            _PageTip(
              text: tip,
              memo: widget.memo,
              hintStyle: style,
              padding: padding,
              color: colors.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          // 上下の端を通る文字は、紙に溶けるように薄くして切れ端を見せない。
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: _topPadding,
            child: _EdgeFade(color: paper, edge: Alignment.topCenter),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottom,
            child: _EdgeFade(color: paper, edge: Alignment.bottomCenter),
          ),
        ],
      ),
    );
  }
}

/// [edge] の側へ向けて、紙の色 [color] に溶かす重ね塗り。
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.color, required this.edge});

  final Color color;
  final Alignment edge;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: -edge,
            end: edge,
            colors: [color.withValues(alpha: 0), color],
            stops: const [0, 0.7],
          ),
        ),
      ),
    );
  }
}

/// 書き始めるまでの間、ヒント文のすぐ下に添える小さな案内。
class _PageTip extends StatelessWidget {
  const _PageTip({
    required this.text,
    required this.memo,
    required this.hintStyle,
    required this.padding,
    required this.color,
  });

  final String text;
  final Memo memo;

  /// ヒント文の書式。1 行分の高さだけ下げて置くために使う。
  final TextStyle hintStyle;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final hintSize = scaler.scale(hintStyle.fontSize!);
          // 狭いときや文字が大きいときは、ヒント文が折り返して重なるので出さない。
          if (constraints.maxHeight - padding.vertical < scaler.scale(13) * 8 ||
              constraints.maxWidth - padding.horizontal < hintSize * 6) {
            return const SizedBox.shrink();
          }
          return ListenableBuilder(
            listenable: memo.controller,
            builder: (context, child) => AnimatedOpacity(
              opacity: memo.text.isEmpty ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: child,
            ),
            child: Padding(
              padding: padding.copyWith(
                top: padding.top + hintSize * hintStyle.height! + 8,
              ),
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  letterSpacing: 0.2,
                  color: color,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
