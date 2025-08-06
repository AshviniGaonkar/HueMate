import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class MyResultsPage extends StatefulWidget {
  const MyResultsPage({super.key});

  @override
  State<MyResultsPage> createState() => _MyResultsPageState();
}

class _MyResultsPageState extends State<MyResultsPage> {
  List<dynamic> _results = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _fetchUserResults();
  }

  Future<void> _fetchUserResults() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _errorMessage = "User not logged in.";
        _isLoading = false;
      });
      return;
    }

    final url = Uri.parse('http://192.168.1.8/get_results.php');

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"firebase_uid": user.uid}),
      );

      if (!response.headers['content-type']!.contains('application/json')) {
        throw FormatException("Expected JSON but got: ${response.body}");
      }

      final data = jsonDecode(response.body);

      if (data["status"] == "success") {
        setState(() {
          _results = data["data"] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = "Server error: ${data["message"] ?? "Unknown error"}";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "Error fetching results: $e";
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteResult(int index) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final url = Uri.parse('http://192.168.1.8/delete_result.php');
    final imageUrl = _results[index]["imageUrl"];

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "firebase_uid": user.uid,
          "imageUrl": imageUrl,
        }),
      );

      final data = jsonDecode(response.body);
      if (data["status"] == "success") {
        setState(() {
          _results.removeAt(index);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Delete failed: ${data["message"] ?? "Unknown error"}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error deleting result: $e")),
      );
    }
  }

  List<dynamic> _filteredResults() {
    if (_filter == 'All') return _results;
    return _results
        .where((r) => (r["skin_tone"]?.toString().toLowerCase() ?? '') == _filter.toLowerCase())
        .toList();
  }

  Widget _buildResultCard(Map<String, dynamic> result, int index) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      elevation: 6,
      shadowColor: Colors.deepPurple.withOpacity(0.3),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.color_lens, color: Colors.deepPurple),
                const SizedBox(width: 8),
                Text(
                  "Skin Tone: ${result["skin_tone"] ?? "N/A"}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.access_time, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  result["timestamp"] ?? "N/A",
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
            const Divider(height: 20, thickness: 1.2),
            Text(
              result["result"] ?? "No result available.",
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.bottomRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[400],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _deleteResult(index),
                icon: const Icon(Icons.delete),
                label: const Text("Delete"),
              ),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Results"),
        centerTitle: true,
        backgroundColor: Colors.deepPurple,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
          ? Center(
        child: Text(
          _errorMessage,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.red),
        ),
      )
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: DropdownButtonFormField<String>(
              value: _filter,
              decoration: InputDecoration(
                labelText: "Filter by Skin Tone",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              items: ["All", "Warm Olive", "Cool Deep", "Neutral Fair"]
                  .map((e) => DropdownMenuItem(
                value: e,
                child: Text(e),
              ))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _filter = value;
                  });
                }
              },
            ),
          ),
          Expanded(
            child: _filteredResults().isEmpty
                ? const Center(child: Text("No results found for this filter."))
                : ListView.builder(
              itemCount: _filteredResults().length,
              itemBuilder: (context, index) {
                final filteredIndex = _results.indexOf(_filteredResults()[index]);
                return _buildResultCard(_filteredResults()[index], filteredIndex);
              },
            ),
          ),
        ],
      ),
    );
  }
}
