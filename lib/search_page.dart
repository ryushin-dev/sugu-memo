import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'line_icon.dart';
import 'memo_search.dart';
import 'theme.dart';

const _fadeDuration = Duration(milliseconds: 200);

/// 検索画面を開く。結果に触れたらそのページを返し、閉じただけなら null を返す。
///
/// [query] には検索語を渡しておく。閉じた後も残るので、次に開くときの初期値になる。
Future<SearchHit?> showSearchPage(
  BuildContext context, {
  required List<String> texts,
  required TextEditingController query,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(
    PageRouteBuilder<SearchHit>(
      transitionDuration: still ? Duration.zero : _fadeDuration,
      reverseTransitionDuration: still ? Duration.zero : _fadeDuration,
      pageBuilder: (_, _, _) => SearchPage(texts: texts, query: query),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurveTween(curve: Curves.easeOut).animate(animation),
        child: child,
      ),
    ),
  );
}

/// 全ページから探す画面。打つそばから結果を並べる。
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.texts, required this.query});

  final List<String> texts;
  final TextEditingController query;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final _search = MemoSearch(widget.texts);
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  late String _query;
  late List<SearchHit> _hits;

  @override
  void initState() {
    super.initState();
    _query = queryOf(widget.query.value);
    _hits = _search.search(_query);
    widget.query.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    widget.query.removeListener(_onQueryChanged);
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    final query = queryOf(widget.query.value);
    if (query == _query) return;
    setState(() {
      _query = query;
      _hits = _search.search(query);
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _clear() {
    widget.query.clear();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle(theme, theme.colorScheme.surfaceContainerLowest),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Scaffold(
          backgroundColor: theme.colorScheme.surfaceContainerLowest,
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: Column(
                  children: [
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      child: _buildField(theme.colorScheme),
                    ),
                    Expanded(child: _buildResults()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: panelDecoration(colors),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 14, right: 10),
                    child: LineIcon(
                      LineIcons.search,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: widget.query,
                      focusNode: _focusNode,
                      autofocus: true,
                      // 結果に触れる前にキーボードが閉じて、位置がずれるのを防ぐ。
                      onTapOutside: (_) {},
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      cursorRadius: const Radius.circular(1),
                      cursorHeight: MediaQuery.textScalerOf(context).scale(20),
                      style: TextStyle(fontSize: 16, color: colors.onSurface),
                      decoration: InputDecoration(
                        hintText: 'すべてのページから探す',
                        hintMaxLines: 1,
                        hintStyle: TextStyle(
                          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: widget.query,
                    builder: (context, _) => widget.query.text.isEmpty
                        ? const SizedBox(width: 14, height: 48)
                        : IconButton(
                            tooltip: '検索語を消す',
                            onPressed: _clear,
                            icon: Icon(
                              CupertinoIcons.clear_circled_solid,
                              size: 17,
                              color: colors.onSurfaceVariant.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: colors.onSurfaceVariant,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: mincho.copyWith(fontSize: 14),
            ),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_query.trim().isEmpty) {
      return const _Message(
        title: 'ことばの一部でも見つかります',
        detail: '空白で区切ると、すべてを含むページに絞れます',
      );
    }
    if (_hits.isEmpty) {
      return const _Message(
        title: '見つかりませんでした',
        detail: 'ことばを短くすると、見つかるかもしれません',
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _hits.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _Result(
        hit: _hits[index],
        onTap: () => Navigator.of(context).pop(_hits[index]),
      ),
    );
  }
}

/// 見つかったページ 1 枚分の面。
class _Result extends StatelessWidget {
  const _Result({required this.hit, required this.onTap});

  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final marker = TextStyle(backgroundColor: matchColor(colors));
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: panelDecoration(colors),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(panelRadius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 13, 18, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${hit.number}ページ目',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.4,
                      color: colors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final part in hit.snippet)
                          TextSpan(
                            text: part.text,
                            style: part.matched ? marker : null,
                          ),
                      ],
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      letterSpacing: 0.2,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 結果がないときに、静かに添える案内。
class _Message extends StatelessWidget {
  const _Message({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: colors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
