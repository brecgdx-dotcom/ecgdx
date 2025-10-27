import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';

class PredictionView extends StatefulWidget {
  final ApiClient api;
  final int ecgId;
  final bool langPt;
  const PredictionView({super.key, required this.api, required this.ecgId, required this.langPt});

  @override
  State<PredictionView> createState() => _PredictionViewState();
}

class _PredictionViewState extends State<PredictionView> {
  InferResponse? _preds;
  PtBxlLabels? _labels;
  String? _error;
  bool _mostrarGT = true;

  ExplainResponse? _nota;
  String? _erroNota;
  bool _gerandoNota = false;

  static const _discPt = 'Este texto é educacional e não substitui avaliação clínica.';
  static const _discEn = 'This text is educational and not clinical advice.';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _error = null; _preds = null; _labels = null; _nota = null; _erroNota = null; _gerandoNota = false; });
    try {
      final preds = await widget.api.inferByEcgId(widget.ecgId);
      final labels = await widget.api.fetchLabels(widget.ecgId, translate: widget.langPt ? 'pt' : null);
      setState(() { _preds = preds; _labels = labels; });
    } catch (e) { setState(() => _error = e.toString()); }
  }

  Future<void> _gerarNota() async {
    if (_preds == null || _labels == null) return;
    setState(() { _gerandoNota = true; _erroNota = null; _nota = null; });
    try {
      final res = await widget.api.explain(
        ecgId: _labels!.ecgId,
        predictions: _preds!.topk,
        groundTruthLabels: _labels!.scpCodesModelIntersectionGe50,
        patient: {
          if (_labels!.patient?.age != null) 'age': _labels!.patient!.age,
          if (_labels!.patient?.sex != null) 'sex': _labels!.patient!.sex,
          if (_labels!.patient?.heartRate != null) 'heart_rate': _labels!.patient!.heartRate,
        },
        mode: 'general-info',
        lang: widget.langPt ? 'pt' : 'en',
      );
      setState(() { _nota = res; _gerandoNota = false; });
    } catch (e) { setState(() { _erroNota = e.toString(); _gerandoNota = false; }); }
  }

  Widget _chips(List<LabelProb> probs) => Wrap(
        spacing: 8, runSpacing: 8,
        children: probs.map((lp) => Chip(label: Text('${lp.label} ${(lp.prob * 100).toStringAsFixed(1)}%'))).toList(),
      );

  Widget _groundTruth(PtBxlLabels labels) {
    final langPt = widget.langPt;
    final narrative = (langPt ? (labels.reportPt ?? labels.report) : labels.report) ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(langPt ? 'Rótulos PTB‑XL (≥50)' : 'PTB‑XL ground truth (≥50)', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: labels.scpCodesPresentGe50.map((c) => Chip(label: Text(c))).toList()),
        const SizedBox(height: 12),
        if (narrative.trim().isNotEmpty) ...[
          Text(langPt ? 'Narrativa (PTB‑XL)' : 'Original narrative (PTB‑XL)', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          SelectableText(narrative, style: const TextStyle(fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Text(
          langPt
              ? 'Observação: “Ground truth” deriva de scp_codes≥50; a narrativa é proveniente do PTB‑XL.'
              : 'Note: “Ground truth” derives from scp_codes≥50; narrative is from PTB‑XL.',
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final langPt = widget.langPt;
    if (_error != null) return Text(langPt ? 'Erro: $_error' : 'Error: $_error', style: const TextStyle(color: Colors.red));
    if (_preds == null || _labels == null) return const Center(child: CircularProgressIndicator());

    final preds = _preds!;
    final labels = _labels!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(langPt ? 'Exibir rótulos PTB‑XL (≥50)' : 'Show PTB‑XL ground truth (≥50)'),
          value: _mostrarGT, onChanged: (v) => setState(() => _mostrarGT = v), contentPadding: EdgeInsets.zero,
        ),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          final isWide = constraints.maxWidth > 700;

          final left = Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(langPt ? 'Principais predições' : 'Top predictions', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              _chips(preds.topk),
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    final url = Uri.parse(widget.api.plotUrl(labels.ecgId));
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(langPt ? 'Abrir traçado do ECG' : 'Open ECG Plot'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final url = Uri.parse(widget.api.plotDownloadUrl(labels.ecgId));
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.download),
                  label: Text(langPt ? 'Salvar PNG' : 'Save PNG'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    langPt ? _discPt : _discEn,
                    softWrap: true, overflow: TextOverflow.ellipsis, maxLines: 3,
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ),
              ]),
            ]),
          );

          final right = _mostrarGT ? Expanded(child: _groundTruth(labels)) : const SizedBox.shrink();

          return isWide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [left, const SizedBox(width: 24), right])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [left, const SizedBox(height: 16), right]);
        }),
        const SizedBox(height: 8),
        Row(children: [
          OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(langPt ? 'Recarregar' : 'Reload')),
          const SizedBox(width: 12),
          if (labels.patient != null)
            Text(
              langPt
                  ? 'Paciente: id=${labels.patient!.patientId ?? "-"}  idade=${labels.patient!.age?.toStringAsFixed(0) ?? "-"}  sexo=${labels.patient!.sex ?? "-"}  FC=${labels.patient!.heartRate?.toStringAsFixed(0) ?? "-"}'
                  : 'Patient: id=${labels.patient!.patientId ?? "-"} age=${labels.patient!.age?.toStringAsFixed(0) ?? "-"} sex=${labels.patient!.sex ?? "-"} hr=${labels.patient!.heartRate?.toStringAsFixed(0) ?? "-"}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
        ]),
        Card(
          margin: const EdgeInsets.only(top: 16),
          elevation: 0.5,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 8),
                Text(langPt ? 'Nota educacional gerada por IA' : 'AI‑generated educational note', style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (_gerandoNota) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                if (!_gerandoNota)
                  OutlinedButton.icon(onPressed: _gerarNota, icon: const Icon(Icons.auto_awesome), label: Text(langPt ? 'Gerar' : 'Generate')),
              ]),
              const SizedBox(height: 8),
              if (_erroNota != null) Text((langPt ? 'Erro: ' : 'Error: ') + _erroNota!, style: const TextStyle(color: Colors.red)),
              if (_nota != null) ...[
                const SizedBox(height: 4),
                SelectableText(_nota!.impression, style: const TextStyle(fontSize: 14)),
                if (_nota!.limitations.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(langPt ? 'Limitações' : 'Limitations', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  ..._nota!.limitations.map((h) => Text('• $h')),
                ],
                const SizedBox(height: 8),
                Text((langPt ? _discPt : _discEn), style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ],
              if (_nota == null && !_gerandoNota && _erroNota == null)
                Text(
                  langPt
                      ? 'Pressione “Gerar” para criar um resumo educacional conciso dos achados, separado da narrativa original.'
                      : 'Press “Generate” for a concise educational summary, kept separate from the original narrative.',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
            ]),
          ),
        ),
      ],
    );
  }
}