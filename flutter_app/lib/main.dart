import 'dart:convert';
import 'dart:io' show File;
import 'dart:async';
import 'dart:typed_data';
import 'package:universal_html/html.dart' as html;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';

class SyntheticDataModel extends ChangeNotifier {
  String _rawInputData = '';
  String? _generatedCsvContent;
  int? _numAttacks;
  int? _numNonAttacks;
  int? _totalRecords;
  Map<String, dynamic>? _dataInfo;
  Map<String, dynamic>? _describeStats;
  List<List<int>>? _confusionMatrix;
  List<List<int>>? _syntheticConfusionMatrix;
  double? _accuracy;
  double? _precision;
  double? _recall;
  double? _f1Score;
  Map<String, int>? _attackTypeCounts;
  String _statusMessage = 'Waiting for dataset file upload.';
  bool _isProcessing = false;

  final String _backendUrl = 'http://127.0.0.1:5000';

  String get rawInputData => _rawInputData;
  String? get generatedCsvContent => _generatedCsvContent;
  int? get numAttacks => _numAttacks;
  int? get numNonAttacks => _numNonAttacks;
  int? get totalRecords => _totalRecords;
  Map<String, dynamic>? get dataInfo => _dataInfo;
  Map<String, dynamic>? get describeStats => _describeStats;
  List<List<int>>? get confusionMatrix => _confusionMatrix;
  List<List<int>>? get syntheticConfusionMatrix => _syntheticConfusionMatrix;
  double? get accuracy => _accuracy;
  double? get precision => _precision;
  double? get recall => _recall;
  double? get f1Score => _f1Score;
  Map<String, int>? get attackTypeCounts => _attackTypeCounts;
  String get statusMessage => _statusMessage;
  bool get isProcessing => _isProcessing;

  void setRawInputData(String data) {
    if (_rawInputData != data) {
      _rawInputData = data;
      _statusMessage = _rawInputData.trim().isNotEmpty ? 'Dataset uploaded. Ready to generate.' : 'Waiting for dataset file upload.';
      notifyListeners();
    }
  }

  Future<void> generateSyntheticData() async {
    if (_isProcessing) return;

    if (_rawInputData.trim().isEmpty) {
      _statusMessage = 'Please upload a dataset file before generating.';
      notifyListeners();
      return;
    }

    _isProcessing = true;
    _statusMessage = 'Generating synthetic metadata using Quantum qGAN...';
    _generatedCsvContent = null;
    _numAttacks = null;
    _numNonAttacks = null;
    _totalRecords = null;
    _dataInfo = null;
    _describeStats = null;
    _confusionMatrix = null;
    _syntheticConfusionMatrix = null;
    _accuracy = null;
    _precision = null;
    _recall = null;
    _f1Score = null;
    _attackTypeCounts = null;
    notifyListeners();

    try {
      final Uri uri = Uri.parse('$_backendUrl/generate');
      debugPrint('Sending request to backend: $_backendUrl/generate');

      final http.Response response = await http.post(
        uri,
        headers: {'Content-Type': 'text/plain'},
        body: _rawInputData,
      ).timeout(const Duration(minutes: 20));

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body preview: ${response.body.substring(0, response.body.length.clamp(0, 200))}...');

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonResponse = json.decode(response.body);
        _generatedCsvContent = jsonResponse['synthetic_csv'] ?? '';
        _numAttacks = (jsonResponse['num_attacks'] as num?)?.toInt() ?? 0;
        _numNonAttacks = (jsonResponse['num_non_attacks'] as num?)?.toInt() ?? 0;
        _totalRecords = (jsonResponse['total_records'] as num?)?.toInt() ?? 0;
        _dataInfo = Map<String, dynamic>.from(jsonResponse['data_info'] ?? {});
        _describeStats = Map<String, dynamic>.from(jsonResponse['describe_stats'] ?? {});
        _confusionMatrix = List<List<int>>.from(
          (jsonResponse['confusion_matrix'] as List<dynamic>).map((dynamic row) => List<int>.from(row)),
        );
        _syntheticConfusionMatrix = List<List<int>>.from(
          (jsonResponse['synthetic_confusion_matrix'] as List<dynamic>).map((dynamic row) => List<int>.from(row)),
        );
        _accuracy = (jsonResponse['accuracy'] as num?)?.toDouble() ?? 0.0;
        _precision = (jsonResponse['precision'] as num?)?.toDouble() ?? 0.0;
        _recall = (jsonResponse['recall'] as num?)?.toDouble() ?? 0.0;
        _f1Score = (jsonResponse['f1_score'] as num?)?.toDouble() ?? 0.0;
        _attackTypeCounts = Map<String, int>.from(jsonResponse['attack_type_counts'] ?? {});
        _statusMessage = 'Synthetic metadata generated successfully.';
      } else {
        _statusMessage = 'Generation failed: ${response.statusCode}\n${response.body}';
      }
    } catch (e) {
      _statusMessage = 'Generation error: $e';
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<void> downloadGeneratedData() async {
    if (_generatedCsvContent != null && _generatedCsvContent!.isNotEmpty) {
      if (kIsWeb) {
        final bytes = Uint8List.fromList(utf8.encode(_generatedCsvContent!));
        final blob = html.Blob([bytes]);
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.document.createElement('a')
          ..setAttribute('href', url)
          ..setAttribute('download', 'synthetic_metadata.csv')
          ..click();
        html.Url.revokeObjectUrl(url);
        _statusMessage = 'Download initiated for synthetic_metadata.csv.';
      } else {
        _statusMessage = 'Download not supported on this platform. Please copy the data manually.';
      }
      notifyListeners();
    } else {
      _statusMessage = 'No data to download.';
      notifyListeners();
    }
  }
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quantum Synthetic Metadata Generator',
      theme: ThemeData(
        primaryColor: Colors.blue,
        colorScheme: const ColorScheme.light(
          primary: Colors.blue,
          secondary: Colors.blueAccent,
          surface: Colors.white,
        ),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(fontFamily: 'Poppins', color: Colors.black87, fontSize: 16),
          displayMedium: TextStyle(fontFamily: 'Poppins', color: Colors.black87, fontSize: 18),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: ChangeNotifierProvider<SyntheticDataModel>(
        create: (context) => SyntheticDataModel(),
        child: const SyntheticDataPage(),
      ),
    );
  }
}

class SyntheticDataPage extends StatefulWidget {
  const SyntheticDataPage({super.key});

  @override
  State<SyntheticDataPage> createState() => _SyntheticDataPageState();
}

class _SyntheticDataPageState extends State<SyntheticDataPage> with SingleTickerProviderStateMixin {
  String? _fileName;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _pickFile(BuildContext context, SyntheticDataModel model) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );

      if (!mounted) return;

      if (result != null && result.files.single.bytes != null) {
        final String content = utf8.decode(result.files.single.bytes!);
        if (!mounted) return;
        setState(() {
          _fileName = result.files.single.name;
        });
        model.setRawInputData(content);
      } else if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final String content = await file.readAsString();
        if (!mounted) return;
        setState(() {
          _fileName = result.files.single.name;
        });
        model.setRawInputData(content);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No file selected or file is empty.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error reading file: $e')),
      );
      model.setRawInputData('');
      setState(() {
        _fileName = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Quantum Cybersecurity Metadata',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 22),
        ),
        backgroundColor: Colors.white,
        elevation: 2,
        foregroundColor: Colors.black87,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Consumer<SyntheticDataModel>(
              builder: (context, model, child) {
                return FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Project Info Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.security, color: Colors.blue, size: 32),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Quantum qGAN Generator',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Generate synthetic cybersecurity metadata using a Quantum Generative Adversarial Network (qGAN) for intrusion detection system (IDS) testing, aligned with SDG 9.',
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 16, color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Upload Section
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Upload NSL-KDD Dataset',
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Upload a CSV file in NSL-KDD format to generate synthetic metadata for cybersecurity analysis.',
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 16, color: Colors.black87),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(12),
                                  color: Colors.white,
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.file_present, color: Colors.grey[600], size: 28),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        _fileName ?? 'No file selected.',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 16,
                                          color: _fileName != null ? Colors.black87 : Colors.grey[600],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: model.isProcessing ? null : () => _pickFile(context, model),
                                icon: model.isProcessing
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.upload_file, size: 24),
                                label: const Text('Upload Dataset'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Generate Button
                      AnimatedOpacity(
                        opacity: model.isProcessing ? 0.5 : 1.0,
                        duration: const Duration(milliseconds: 300),
                        child: ElevatedButton.icon(
                          onPressed: model.isProcessing
                              ? null
                              : () {
                                  _animationController.reset();
                                  _animationController.forward();
                                  model.generateSyntheticData();
                                },
                          icon: model.isProcessing
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.science, size: 24),
                          label: Text(model.isProcessing ? 'Processing...' : 'Generate Metadata'),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Status
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                model.isProcessing ? Icons.hourglass_empty : Icons.info_outline,
                                color: model.isProcessing ? Colors.amber : Colors.blue,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Status: ${model.statusMessage}',
                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 16, color: Colors.black87),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Results Section
                      if (model.generatedCsvContent != null) ...[
                        const Text(
                          'Analysis Results',
                          style: TextStyle(fontFamily: 'Poppins', fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        // Counts
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Dataset Statistics',
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildStatCard('Total Records', model.totalRecords ?? 0, Icons.storage),
                                    _buildStatCard('Attacks', model.numAttacks ?? 0, Icons.warning),
                                    _buildStatCard('Non-Attacks', model.numNonAttacks ?? 0, Icons.check_circle),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Confusion Matrix & Metrics (Synthetic only)
                        if (model.syntheticConfusionMatrix != null) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Classifier Evaluation',
                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 16),
                                  if (model.accuracy != null) Wrap(
                                    spacing: 16,
                                    runSpacing: 8,
                                    children: [
                                      _metricChip('Accuracy', model.accuracy!),
                                      _metricChip('Precision', model.precision ?? 0.0),
                                      _metricChip('Recall', model.recall ?? 0.0),
                                      _metricChip('F1 Score', model.f1Score ?? 0.0),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  _buildConfusionMatrixCard('Confusion Matrix', model.syntheticConfusionMatrix!),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        // Attack Type Breakdown
                        if (model.attackTypeCounts != null) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Attack Type Distribution',
                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    height: 300,
                                    child: BarChart(
                                      BarChartData(
                                        alignment: BarChartAlignment.spaceAround,
                                        barGroups: model.attackTypeCounts!.entries
                                            .toList()
                                            .asMap()
                                            .entries
                                            .map((e) => BarChartGroupData(
                                                  x: e.key,
                                                  barRods: [
                                                    BarChartRodData(
                                                      toY: e.value.value.toDouble(),
                                                      color: Colors.red.shade400,
                                                      width: 20,
                                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                                    ),
                                                  ],
                                                ))
                                            .toList(),
                                        titlesData: FlTitlesData(
                                          bottomTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 60,
                                              getTitlesWidget: (value, meta) {
                                                final types = model.attackTypeCounts!.keys.toList();
                                                return Padding(
                                                  padding: const EdgeInsets.only(top: 12),
                                                  child: Text(
                                                    types[value.toInt()],
                                                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          leftTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 60,
                                              getTitlesWidget: (value, meta) {
                                                return Text(
                                                  value.toInt().toString(),
                                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        borderData: FlBorderData(show: false),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // Packet Size Histogram
                        if (model.generatedCsvContent != null) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Packet Size Distribution',
                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    height: 300,
                                    child: BarChart(
                                      BarChartData(
                                        barGroups: _buildHistogramBars(model.generatedCsvContent!),
                                        titlesData: FlTitlesData(
                                          bottomTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 60,
                                              getTitlesWidget: (value, meta) {
                                                return Padding(
                                                  padding: const EdgeInsets.only(top: 12),
                                                  child: Text(
                                                    (value * 2000 + 100).toInt().toString(),
                                                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          leftTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 60,
                                              getTitlesWidget: (value, meta) {
                                                return Text(
                                                  value.toInt().toString(),
                                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        borderData: FlBorderData(show: false),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // CSV Preview
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Synthetic Metadata Preview',
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  height: 300,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: SingleChildScrollView(
                                    child: SelectableText(
                                      model.generatedCsvContent ?? '',
                                      style: const TextStyle(fontFamily: 'SourceCodePro', fontSize: 14, color: Colors.black87),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Download Button
                        ElevatedButton.icon(
                          onPressed: model.generatedCsvContent != null && !model.isProcessing
                              ? model.downloadGeneratedData
                              : null,
                          icon: const Icon(Icons.download, size: 24),
                          label: const Text('Download Synthetic CSV'),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard(String title, int value, IconData icon) {
    return Expanded(
      child: Card(
        elevation: 4,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: Colors.blue, size: 32),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Colors.black87),
              ),
              Text(
                '$value',
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<BarChartGroupData> _buildHistogramBars(String csv) {
    final lines = csv.split('\n');
    final packetSizes = <double>[];
    for (var i = 1; i < lines.length; i++) {
      final row = lines[i].split(',');
      if (row.isNotEmpty && row[0].isNotEmpty) {
        packetSizes.add(double.tryParse(row[0]) ?? 0.0);
      }
    }
    if (packetSizes.isEmpty) return [];

    final minVal = packetSizes.reduce((a, b) => a < b ? a : b);
    final maxVal = packetSizes.reduce((a, b) => a > b ? a : b);
    const numBins = 10;
    final binSize = (maxVal - minVal) / numBins;
    final bins = List<int>.filled(numBins, 0);

    for (var val in packetSizes) {
      var binIndex = ((val - minVal) / binSize).floor();
      if (binIndex >= numBins) binIndex = numBins - 1;
      bins[binIndex]++;
    }

    return List.generate(numBins, (i) => BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: bins[i].toDouble(),
              color: Colors.blue.shade400,
              width: 20,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            ),
          ],
        ));
  }

  Widget _buildConfusionMatrixCard(String title, List<List<int>> matrix) {
    // sklearn confusion_matrix order: rows=true [0,1], cols=pred [0,1]
    final tn = matrix[0][0];
    final fp = matrix[0][1];
    final fn = matrix[1][0];
    final tp = matrix[1][1];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Table(
              border: TableBorder.all(color: Colors.grey.shade300),
              children: [
                TableRow(children: [
                  _cell(''),
                  _cell('Actually Positive (1)', isHeader: true),
                  _cell('Actually Negative (0)', isHeader: true),
                ]),
                TableRow(children: [
                  _cell('Predicted Positive (1)', isHeader: true),
                  _cell('$tp\nTrue Positives (TPs)', isEmphasis: true),
                  _cell('$fp\nFalse Positives (FPs)'),
                ]),
                TableRow(children: [
                  _cell('Predicted Negative (0)', isHeader: true),
                  _cell('$fn\nFalse Negatives (FNs)'),
                  _cell('$tn\nTrue Negatives (TNs)', isEmphasis: true),
                ]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(String text, {bool isHeader = false, bool isEmphasis = false}) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: isHeader || isEmphasis ? FontWeight.w600 : FontWeight.w400,
          color: isEmphasis ? Colors.green.shade700 : null,
        ),
      ),
    );
  }

  Widget _metricChip(String label, double value) {
    return Chip(
      label: Text(
        '$label: ${value.toStringAsFixed(3)}',
        style: const TextStyle(fontFamily: 'Poppins'),
      ),
      backgroundColor: Colors.blue.shade50,
      side: BorderSide(color: Colors.blue.shade200),
    );
  }
}