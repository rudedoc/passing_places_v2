import 'dart:async';

import 'package:flutter/material.dart';

import 'system_speech_engine.dart';

class SpeechLabScreen extends StatefulWidget {
  const SpeechLabScreen({required this.engine, super.key});

  final SystemSpeechEngine engine;

  @override
  State<SpeechLabScreen> createState() => _SpeechLabScreenState();
}

class _SpeechLabScreenState extends State<SpeechLabScreen> {
  static const _sample =
      'Phoenix Park. Áras an Uachtaráin. The Magazine Fort. Chapelizod. '
      'Dublin, eighteen forty-four.';

  late final TextEditingController _textController;
  double _rate = SystemSpeechEngine.defaultRate;
  bool _loading = true;
  String? _screenError;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: _sample);
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _screenError = null;
    });
    try {
      await widget.engine.prepare();
      _rate = widget.engine.rate;
    } catch (error) {
      _screenError = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _speak() async {
    FocusScope.of(context).unfocus();
    setState(() => _screenError = null);
    try {
      await widget.engine.speak(_textController.text);
    } catch (error) {
      if (mounted) setState(() => _screenError = error.toString());
    }
  }

  Future<void> _selectVoice(String id) async {
    final voice = widget.engine.voices.firstWhere((voice) => voice.id == id);
    try {
      await widget.engine.selectVoice(voice);
    } catch (error) {
      if (mounted) setState(() => _screenError = error.toString());
    }
  }

  Future<void> _setRate(double value) async {
    try {
      await widget.engine.setRate(value);
    } catch (error) {
      if (mounted) setState(() => _screenError = error.toString());
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.engine,
      builder: (context, _) {
        final engine = widget.engine;
        final voice = engine.voice;
        final busy =
            _loading ||
            engine.playbackState == SpeechPlaybackState.preparing ||
            engine.playbackState == SpeechPlaybackState.speaking;

        return Scaffold(
          appBar: AppBar(title: const Text('Speech lab')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: [
                Text(
                  'System text-to-speech',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Try installed voices against Irish names and narration text.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 28),
                _PlaybackStatus(engine: engine),
                const SizedBox(height: 24),
                DropdownButtonFormField<String>(
                  key: ValueKey(voice?.id),
                  initialValue: voice?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Installed English voice',
                    border: OutlineInputBorder(),
                  ),
                  items: engine.voices
                      .map(
                        (voice) => DropdownMenuItem(
                          value: voice.id,
                          child: Text(
                            voice.networkRequired
                                ? '${voice.label} · network'
                                : voice.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (id) {
                          if (id != null) unawaited(_selectVoice(id));
                        },
                ),
                if (voice != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _voiceDetails(voice),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 24),
                Text('Speech rate · ${_rate.toStringAsFixed(2)}'),
                Slider(
                  value: _rate,
                  min: 0.3,
                  max: 0.7,
                  divisions: 8,
                  label: _rate.toStringAsFixed(2),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _rate = value),
                  onChangeEnd: busy
                      ? null
                      : (value) => unawaited(_setRate(value)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _textController,
                  minLines: 5,
                  maxLines: 10,
                  style: Theme.of(context).textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Text to speak',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('speech-lab-speak'),
                        onPressed: busy || engine.voices.isEmpty
                            ? null
                            : () => unawaited(_speak()),
                        icon: const Icon(Icons.volume_up_outlined),
                        label: const Text('Speak'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      key: const Key('speech-lab-stop'),
                      onPressed: engine.canStop
                          ? () => unawaited(engine.stop())
                          : null,
                      child: const Text('Stop'),
                    ),
                  ],
                ),
                if (_loading) ...[
                  const SizedBox(height: 24),
                  const LinearProgressIndicator(),
                ],
                if (_screenError ?? engine.lastError case final error?) ...[
                  const SizedBox(height: 20),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _loading ? null : () => unawaited(_prepare()),
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlaybackStatus extends StatelessWidget {
  const _PlaybackStatus({required this.engine});

  final SystemSpeechEngine engine;

  @override
  Widget build(BuildContext context) {
    final speaking = engine.playbackState == SpeechPlaybackState.speaking;
    return Row(
      children: [
        Icon(
          speaking ? Icons.graphic_eq : Icons.circle_outlined,
          color: speaking ? const Color(0xffe0a63a) : const Color(0xffaaa294),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            engine.currentWord == null
                ? engine.playbackState.label
                : '${engine.playbackState.label} · ${engine.currentWord}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    );
  }
}

String _voiceDetails(SpeechVoice voice) {
  final details = <String>[
    voice.networkRequired ? 'Network required' : 'Available offline',
    if (voice.quality != null) 'quality ${voice.quality}',
    if (voice.identifier != null) voice.identifier!,
  ];
  return details.join(' · ');
}
