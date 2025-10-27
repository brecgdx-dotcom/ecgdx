import 'dart:convert';
import 'package:http/http.dart' as http;

class LabelProb {
  final String label;
  final double prob;
  final String? description;
  final String? group;
  LabelProb({required this.label, required this.prob, this.description, this.group});
  factory LabelProb.fromJson(Map<String, dynamic> j) => LabelProb(
        label: j['label'],
        prob: (j['prob'] as num).toDouble(),
        description: j['description'],
        group: j['group'],
      );
  Map<String, dynamic> toJson() => {
        'label': label,
        'prob': prob,
        'description': description,
        'group': group,
      };
}

class InferResponse {
  final int fs;
  final List<String> classes;
  final List<LabelProb> topk;
  final List<LabelProb> thresholded;
  final List<double> rawProbs;
  final String? notes;
  final String disclaimer;
  InferResponse({
    required this.fs,
    required this.classes,
    required this.topk,
    required this.thresholded,
    required this.rawProbs,
    required this.notes,
    required this.disclaimer,
  });
  factory InferResponse.fromJson(Map<String, dynamic> j) => InferResponse(
        fs: j['fs'],
        classes: ((j['classes'] as List).map((e) => e.toString())).toList(),
        topk: ((j['topk'] as List).map((e) => LabelProb.fromJson(e))).toList(),
        thresholded: ((j['thresholded'] as List).map((e) => LabelProb.fromJson(e))).toList(),
        rawProbs: ((j['raw_probs'] as List).map((e) => (e as num).toDouble())).toList(),
        notes: j['notes'],
        disclaimer: j['disclaimer'],
      );
}

class PtBxlPatient {
  final int? patientId;
  final double? age;
  final String? sex;
  final double? heartRate;
  final int? stratFold;
  PtBxlPatient({this.patientId, this.age, this.sex, this.heartRate, this.stratFold});
  factory PtBxlPatient.fromJson(Map<String, dynamic>? j) => PtBxlPatient(
        patientId: j?['patient_id'],
        age: (j?['age'] as num?)?.toDouble(),
        sex: j?['sex'],
        heartRate: (j?['heart_rate'] as num?)?.toDouble(),
        stratFold: j?['strat_fold'],
      );
}

class PtBxlLabels {
  final int ecgId;
  final Map<String, double> scpCodes;
  final List<String> scpCodesPresentGe50;
  final List<String> scpCodesModelIntersectionGe50;
  final String? report;
  final String? reportPt;
  final PtBxlPatient? patient;
  PtBxlLabels({
    required this.ecgId,
    required this.scpCodes,
    required this.scpCodesPresentGe50,
    required this.scpCodesModelIntersectionGe50,
    required this.report,
    required this.reportPt,
    required this.patient,
  });
  factory PtBxlLabels.fromJson(Map<String, dynamic> j) => PtBxlLabels(
        ecgId: j['ecg_id'],
        scpCodes: Map<String, double>.from(
          (j['scp_codes'] as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())),
        ),
        scpCodesPresentGe50: ((j['scp_codes_present_ge50'] as List).map((e) => e.toString())).toList(),
        scpCodesModelIntersectionGe50:
            ((j['scp_codes_model_intersection_ge50'] as List).map((e) => e.toString())).toList(),
        report: j['report'],
        reportPt: j['report_pt'],
        patient: PtBxlPatient.fromJson(j['patient'] as Map<String, dynamic>?),
      );
}

class ExplainResponse {
  final String impression;
  final List<String> highlights;
  final List<String> limitations;
  final String disclaimer;
  ExplainResponse({required this.impression, required this.highlights, required this.limitations, required this.disclaimer});
  factory ExplainResponse.fromJson(Map<String, dynamic> j) => ExplainResponse(
        impression: j['impression'] ?? '',
        highlights: ((j['highlights'] as List?) ?? const []).map((e) => e.toString()).toList(),
        limitations: ((j['limitations'] as List?) ?? const []).map((e) => e.toString()).toList(),
        disclaimer: j['disclaimer'] ?? '',
      );
}

class ApiClient {
  final String baseUrl;
  final http.Client _client;
  ApiClient(this.baseUrl, [http.Client? client]) : _client = client ?? http.Client();

  Future<InferResponse> inferByEcgId(int ecgId) async {
    final uri = Uri.parse('$baseUrl/infer/by-ecg-id');
    final resp = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'ecg_id': ecgId}),
    );
    if (resp.statusCode != 200) {
      throw Exception('infer failed: ${resp.statusCode} ${resp.body}');
    }
    return InferResponse.fromJson(jsonDecode(resp.body));
    }

  Future<PtBxlLabels> fetchLabels(int ecgId, {String? translate}) async {
    final q = translate != null ? '?translate=$translate' : '';
    final uri = Uri.parse('$baseUrl/ptbxl/labels/$ecgId$q');
    final resp = await _client.get(uri);
    if (resp.statusCode != 200) {
      throw Exception('labels failed: ${resp.statusCode} ${resp.body}');
    }
    return PtBxlLabels.fromJson(jsonDecode(resp.body));
  }

  Future<ExplainResponse> explain({
    required int? ecgId,
    required List<LabelProb> predictions,
    required List<String> groundTruthLabels,
    Map<String, dynamic>? patient,
    String mode = 'general-info',
    String lang = 'pt',
    Map<String, dynamic>? context,
  }) async {
    final uri = Uri.parse('$baseUrl/explain');
    final body = {
      'ecg_id': ecgId,
      'predictions': predictions.map((p) => p.toJson()).toList(),
      'ground_truth_labels': groundTruthLabels,
      'patient': patient,
      'mode': mode,
      'lang': lang,
      'context': context,
    };
    final resp = await _client.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
    if (resp.statusCode != 200) {
      throw Exception('explain failed: ${resp.statusCode} ${resp.body}');
    }
    return ExplainResponse.fromJson(jsonDecode(resp.body));
  }

  String plotUrl(int ecgId) => '$baseUrl/ptbxl/plot/$ecgId';
  String plotDownloadUrl(int ecgId) => '$baseUrl/ptbxl/plot/download/$ecgId';
}