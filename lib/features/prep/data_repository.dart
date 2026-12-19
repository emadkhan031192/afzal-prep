import 'package:flutter/services.dart';

import 'models.dart';

class PrepDataRepository {
  const PrepDataRepository({
    this.assetPath = 'assets/data/prep_sample_data.json',
  });

  final String assetPath;

  Future<PrepData> load() async {
    final source = await rootBundle.loadString(assetPath);
    return PrepData.fromJsonString(source);
  }
}
