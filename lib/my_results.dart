// MyResultsPage.dart with Advanced Local Features (No Backend Change)
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:convert';
import 'dart:typed_data';

class MyResultsPage extends StatefulWidget {
  const MyResultsPage({super.key});

  @override
  State<MyResultsPage> createState() => _MyResultsPageState();
}

class _MyResultsPageState extends State<MyResultsPage> {
  List<Map<String, dynamic>> allResults = [];
  List<Map<String, dynamic>> filteredResults = [];
  Set<String> favoriteResults = {}; // Local favorites
  bool isLoading = true;
  String searchQuery = "";
  String selectedSeason = "All";
  String sortOrder = "Newest First";

  @override
  void initState() {
    super.initState();
    fetchResults();
  }

  Future<void> fetchResults() async {
    const url = 'http://192.168.1.2/fetch_results.php';
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          allResults = List<Map<String, dynamic>>.from(data);
          applyFilters();
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  void applyFilters() {
    filteredResults = allResults.where((result) {
      final matchSearch = result["resultText"].toLowerCase().contains(searchQuery.toLowerCase()) ||
          result["imageUrl"].toLowerCase().contains(searchQuery.toLowerCase());
      final matchSeason = selectedSeason == "All" || extractSeason(result["resultText"]).contains(selectedSeason);
      return matchSearch && matchSeason;
    }).toList();

    filteredResults.sort((a, b) {
      final dateA = DateTime.parse(a["timestamp"]);
      final dateB = DateTime.parse(b["timestamp"]);
      return sortOrder == "Newest First" ? dateB.compareTo(dateA) : dateA.compareTo(dateB);
    });

    setState(() {});
  }

  List<String> extractColors(String text) {
    final regex = RegExp(r'Best Colors?:\s*(.+)', caseSensitive: false);
    final match = regex.firstMatch(text);
    if (match != null) {
      return match.group(1)!.split(',').map((c) => c.trim()).toList();
    }
    return [];
  }

  String extractSeason(String text) {
    final regex = RegExp(r'(Cool Winter|Warm Spring|Summer|Autumn)', caseSensitive: false);
    final match = regex.firstMatch(text);
    return match?.group(0) ?? "Unknown";
  }

  Future<void> shareResult(Map<String, dynamic> result) async {
    await Share.share("Image: ${result["imageUrl"]}\nTimestamp: ${result["timestamp"]}\nResult: ${result["resultText"]}");
  }

  Future<void> generatePdf(Map<String, dynamic> result) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Color Analysis Result', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 12),
            pw.Text("Image: ${result["imageUrl"]}"),
            pw.Text("Timestamp: ${result["timestamp"]}"),
            pw.SizedBox(height: 8),
            pw.Text("Gemini Result:"),
            pw.Text(result["resultText"] ?? "No analysis found."),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("My Results")),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: fetchResults,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: "Search by keyword or image name",
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      searchQuery = value;
                      applyFilters();
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      DropdownButton<String>(
                        value: selectedSeason,
                        items: ["All", "Cool Winter", "Warm Spring", "Summer", "Autumn"]
                            .map((season) => DropdownMenuItem(value: season, child: Text(season)))
                            .toList(),
                        onChanged: (value) {
                          selectedSeason = value!;
                          applyFilters();
                        },
                      ),
                      DropdownButton<String>(
                        value: sortOrder,
                        items: ["Newest First", "Oldest First"]
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (value) {
                          sortOrder = value!;
                          applyFilters();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: filteredResults.isEmpty
                  ? const Center(child: Text("No results match your filters."))
                  : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filteredResults.length,
                itemBuilder: (context, index) {
                  final result = filteredResults[index];
                  final season = extractSeason(result["resultText"]);
                  final palette = extractColors(result["resultText"]);
                  return Card(
                    elevation: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("🖼 ${result["imageUrl"]}", style: const TextStyle(fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: Icon(
                                  favoriteResults.contains(result["imageUrl"])
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: Colors.pink,
                                ),
                                onPressed: () {
                                  setState(() {
                                    final image = result["imageUrl"];
                                    if (favoriteResults.contains(image)) {
                                      favoriteResults.remove(image);
                                    } else {
                                      favoriteResults.add(image);
                                    }
                                  });
                                },
                              )
                            ],
                          ),
                          Text("⏰ ${result["timestamp"]}"),
                          const SizedBox(height: 8),
                          Chip(label: Text(season), backgroundColor: Colors.blue.shade100),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: palette
                                .map((colorName) => Chip(
                              label: Text(colorName),
                              backgroundColor: Colors.grey.shade200,
                            ))
                                .toList(),
                          ),
                          const SizedBox(height: 10),
                          ExpansionTile(
                            title: const Text("Gemini Result"),
                            children: [
                              Text(result["resultText"] ?? "No analysis found."),
                            ],
                          ),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () => shareResult(result),
                                icon: const Icon(Icons.share),
                                label: const Text("Share"),
                              ),
                              TextButton.icon(
                                onPressed: () => generatePdf(result),
                                icon: const Icon(Icons.picture_as_pdf),
                                label: const Text("Download PDF"),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}