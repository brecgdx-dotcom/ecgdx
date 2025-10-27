import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'services/api_client.dart';
import 'widgets/prediction_view.dart';

String defaultBaseUrl() {
  if (kIsWeb) return 'http://127.0.0.1:8000';
  switch (defaultTargetPlatform) {
    case TargetPlatform.android: return 'http://10.0.2.2:8000';
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.fuchsia: return 'http://127.0.0.1:8000';
  }
}

void main() {
  runApp(const ECGDxApp());
}

class ECGDxApp extends StatefulWidget {
  const ECGDxApp({super.key});
  @override
  State<ECGDxApp> createState() => _ECGDxAppState();
}

class _ECGDxAppState extends State<ECGDxApp> {
  bool _langPt = true; // PT-BR by default
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ECGx',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal), useMaterial3: true),
      home: HomePage(langPt: _langPt, onToggleLang: () => setState(() => _langPt = !_langPt)),
    );
  }
}

class HomePage extends StatefulWidget {
  final bool langPt;
  final VoidCallback onToggleLang;
  const HomePage({super.key, required this.langPt, required this.onToggleLang});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final TextEditingController _baseUrlCtrl;
  final TextEditingController _ecgIdCtrl = TextEditingController(text: '87');
  InferResponse? _lastResponse;
  String? _error;
  bool _showPrediction = false;

  @override
  void initState() {
    super.initState();
    _baseUrlCtrl = TextEditingController(text: defaultBaseUrl());
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _ecgIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() { _error = null; _lastResponse = null; _showPrediction = false; });
    final baseUrl = _baseUrlCtrl.text.trim();
    final api = ApiClient(baseUrl);
    final ecgId = int.tryParse(_ecgIdCtrl.text.trim());
    if (ecgId == null) {
      setState(() => _error = widget.langPt ? 'Informe um ecg_id válido.' : 'Enter a valid ecg_id.');
      return;
    }
    try {
      final r = await api.inferByEcgId(ecgId);
      setState(() { _lastResponse = r; _showPrediction = true; });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Widget _buildPrediction() {
    if (!_showPrediction) return const SizedBox.shrink();
    final api = ApiClient(_baseUrlCtrl.text.trim());
    final id = int.tryParse(_ecgIdCtrl.text.trim()) ?? 1;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: PredictionView(api: api, ecgId: id, langPt: widget.langPt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).size.width > 600 ? 32.0 : 16.0;
    final langPt = widget.langPt;

    return Scaffold(
      appBar: AppBar(
        title: Text(langPt ? 'ECGx – Inferência PTB‑XL' : 'ECGx – PTB‑XL Inference'),
        actions: [
          IconButton(
            tooltip: langPt ? 'Alternar para EN' : 'Switch to PT-BR',
            onPressed: widget.onToggleLang,
            icon: const Icon(Icons.translate),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          Text(langPt ? 'Configurações do Backend' : 'Backend Settings', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _baseUrlCtrl,
            decoration: InputDecoration(
              labelText: langPt ? 'URL Base do Backend' : 'Backend Base URL',
              hintText: 'http://127.0.0.1:8000',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Text(langPt ? 'Inferência' : 'Inference', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _ecgIdCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'PTB‑XL ecg_id',
              hintText: langPt ? 'Informe um ecg_id (ex.: 87)' : 'Enter an ecg_id (e.g., 87)',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: _fetch,
                icon: const Icon(Icons.play_arrow),
                label: Text(langPt ? 'Executar Inferência' : 'Run Inference'),
              ),
              const SizedBox(width: 12),
              if (_lastResponse != null) Text('fs=${_lastResponse!.fs} • ${_lastResponse!.classes.length} classes'),
            ],
          ),
          const SizedBox(height: 8),
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          _buildPrediction(),
          const SizedBox(height: 16),
          Text(
            langPt
                ? 'Aviso: Aplicativo para fins educacionais e de pesquisa. Não é um dispositivo médico.'
                : 'Note: This app is for research and educational purposes only. It is not a medical device.',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}