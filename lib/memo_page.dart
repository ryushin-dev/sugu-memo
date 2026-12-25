import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// メモ本文の保存キー。
const memoKey = 'memo';

/// 入力が止まってから保存するまでの待ち時間。
const saveDelay = Duration(milliseconds: 400);

class MemoPage extends StatefulWidget {
  const MemoPage({super.key, required this.prefs, required this.banner});

  final SharedPreferences prefs;
  final Widget banner;

  @override
  State<MemoPage> createState() => _MemoPageState();
}

class _MemoPageState extends State<MemoPage> {
  late final TextEditingController _controller;
  late final AppLifecycleListener _lifecycle;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    final text = widget.prefs.getString(memoKey) ?? '';
    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    // 待ち時間中にアプリを離れても、最後の入力を失わないようにする。
    _lifecycle = AppLifecycleListener(onInactive: _flush, onHide: _flush);
  }

  @override
  void dispose() {
    _flush();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _scheduleSave(String _) {
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, _save);
  }

  void _flush() {
    if (_saveTimer?.isActive ?? false) _save();
  }

  void _save() {
    _saveTimer?.cancel();
    unawaited(widget.prefs.setString(memoKey, _controller.text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: _scheduleSave,
                autofocus: true,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(fontSize: 18, height: 1.5),
                decoration: const InputDecoration(
                  hintText: 'メモを入力',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(16),
                ),
              ),
            ),
            widget.banner,
          ],
        ),
      ),
    );
  }
}
