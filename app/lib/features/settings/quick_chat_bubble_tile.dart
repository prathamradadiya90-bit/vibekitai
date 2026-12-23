import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class QuickChatBubbleTile extends StatefulWidget {
  const QuickChatBubbleTile({super.key});

  @override
  State<QuickChatBubbleTile> createState() => _QuickChatBubbleTileState();
}

class _QuickChatBubbleTileState extends State<QuickChatBubbleTile>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.vibekit.vibekit_ai/bubble');
  static const _fallback =
      'Select text and choose “Reply with ReplyVibe”, or use Share → ReplyVibe AI.';
  bool _enabled = false;
  bool _waitingForPermission = false;
  bool _busy = false;
  String? _hint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _channel.setMethodCallHandler((call) async {
      if (mounted && call.method == 'bubbleChanged') {
        setState(() => _enabled = call.arguments == true);
      }
    });
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final requested = _waitingForPermission;
    _waitingForPermission = false;
    try {
      final status = await _channel.invokeMapMethod<String, bool>('status');
      if (!mounted) return;
      setState(() => _enabled = status?['enabled'] == true);
      if (requested && !_enabled) {
        if (status?['allowed'] == true) {
          await _channel.invokeMethod<void>('startBubble');
        } else {
          setState(() => _hint = 'Overlay access is off. $_fallback');
        }
      }
    } on PlatformException {
      _unavailable();
    } on MissingPluginException {
      _unavailable();
    }
  }

  void _unavailable() {
    if (!mounted) return;
    setState(() {
      _waitingForPermission = false;
      _enabled = false;
      _hint = 'Bubble unavailable. $_fallback';
    });
  }

  Future<void> _toggle(bool enable) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _hint = null;
    });
    try {
      if (!enable) {
        await _channel.invokeMethod<void>('stopBubble');
        if (mounted) setState(() => _enabled = false);
        return;
      }
      final status = await _channel.invokeMapMethod<String, bool>('status');
      if (!mounted) return;
      final allowed = status?['allowed'] == true;
      final consent = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Show Quick Chat Bubble?'),
          scrollable: true,
          content: Text(
            'ReplyVibe displays a movable button over other apps until you turn it off here or tap Stop bubble in the notification.\n\n'
            'Tap it to preview copied text. Only Generate sends the message to AI. The bubble never monitors chats or typing.\n\n'
            '${allowed ? '' : 'Choose ReplyVibe AI in Android’s “Display over other apps” settings, allow access, then return here.\n\n'}'
            'Without the bubble, you can still reply. $_fallback',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(allowed ? 'Turn on' : 'Open settings')),
          ],
        ),
      );
      if (consent != true || !mounted) return;
      if (allowed) {
        await _channel.invokeMethod<void>('startBubble');
      } else {
        _waitingForPermission = true;
        await _channel.invokeMethod<void>('openOverlaySettings');
      }
    } on PlatformException {
      _unavailable();
    } on MissingPluginException {
      _unavailable();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      secondary: Icon(Icons.bubble_chart_rounded,
          color: Theme.of(context).colorScheme.primary),
      title: const Text('Quick Chat Bubble',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(
        _enabled
            ? 'Copy a message, then tap the bubble. Drag to move.'
            : _hint ?? 'Open quick replies over other apps',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      value: _enabled,
      onChanged: _busy ? null : _toggle,
    );
  }
}
