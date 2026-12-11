import 'dart:typed_data';

import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

Options _authorized(String token) =>
    Options(headers: {'Authorization': 'Bearer $token'});

final _library = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, token) async {
      final response = await ref.watch(dioProvider).get<List<dynamic>>(
        '/api/materials', options: _authorized(token),
      );
      return response.data!.cast<Map<String, dynamic>>();
    });

class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  bool _busy = false;

  bool _current(String token) =>
      mounted && ref.read(authProvider).value?.token == token;

  Future<void> _run(String token, Future<void> Function(Dio) action) async {
    if (_busy || !_current(token)) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(dioProvider));
    } catch (error) {
      if (!_current(token)) return;
      final status = error is DioException ? error.response?.statusCode : null;
      if (status == 401) {
        await ref.read(authProvider.notifier).clearExpiredSession();
      }
      if (!mounted) return;
      final message = switch (status) {
        401 => 'Your session expired. Sign in again.',
        409 => 'The library holds up to 10 PDFs. Remove one first.',
        413 => 'Choose a PDF no larger than 5 MiB.',
        415 => 'The file is not a PDF.',
        _ => 'Could not complete the request. Please try again.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload(String token) => _run(token, (dio) async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf']),
    ]);
    if (file == null || !_current(token)) return;
    if (await file.length() > 5 * 1024 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a PDF no larger than 5 MiB.')),
        );
      }
      return;
    }
    final bytes = await file.readAsBytes();
    if (!_current(token)) return;
    await dio.post<void>(
      '/api/materials',
      queryParameters: {'title': file.name.characters.take(200).join()},
      data: bytes,
      options: _authorized(token).copyWith(contentType: 'application/pdf'),
    );
    if (_current(token)) ref.invalidate(_library(token));
  });

  Future<void> _open(String token, int id, String title) => _run(token, (dio) async {
    final response = await dio.get<List<int>>(
      '/api/materials/$id/pdf',
      options: _authorized(token).copyWith(responseType: ResponseType.bytes),
    );
    if (!mounted || !_current(token)) return;
    final bytes = Uint8List.fromList(response.data!);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: PdfViewer.data(bytes, sourceName: 'material-$id'),
      ),
    ));
  });

  Future<void> _remove(String token, int id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove PDF?'),
        content: Text(title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true || !_current(token)) return;
    await _run(token, (dio) async {
      await dio.delete<void>('/api/materials/$id', options: _authorized(token));
      if (_current(token)) ref.invalidate(_library(token));
    });
  }

  @override
  Widget build(BuildContext context) {
    final token = ref.watch(authProvider).value?.token;
    return Scaffold(
      appBar: AppBar(title: const Text('Study materials')),
      body: token == null
          ? const Center(child: Text('Sign in from Profile to access your library.'))
          : ref.watch(_library(token)).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) {
                final expired = error is DioException && error.response?.statusCode == 401;
                return Center(child: TextButton(
                  onPressed: () {
                    if (expired) {
                      ref.read(authProvider.notifier).clearExpiredSession();
                    } else {
                      ref.invalidate(_library(token));
                    }
                  },
                  child: Text(expired ? 'Session expired. Sign in again' : 'Could not load PDFs. Retry'),
                ));
              },
              data: (items) => Column(children: [
                if (_busy) const LinearProgressIndicator(),
                Expanded(child: items.isEmpty
                    ? const Center(child: Text('Add a PDF to your private library.'))
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final id = item['id'] as int;
                          final title = item['title'] as String;
                          return ListTile(
                            leading: const Icon(Icons.picture_as_pdf_outlined),
                            title: Text(title),
                            onTap: _busy ? null : () => _open(token, id, title),
                            trailing: IconButton(
                              tooltip: 'Remove PDF',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: _busy ? null : () => _remove(token, id, title),
                            ),
                          );
                        },
                      )),
              ]),
            ),
      floatingActionButton: token == null ? null : FloatingActionButton.extended(
        onPressed: _busy ? null : () => _upload(token),
        icon: const Icon(Icons.upload_file),
        label: const Text('Add PDF'),
      ),
    );
  }
}
