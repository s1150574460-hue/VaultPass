import 'package:flutter/material.dart';

import '../widgets/item_detail_pane.dart';

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({
    super.key,
    required this.itemId,
  });

  final String itemId;

  @override
  Widget build(BuildContext context) {
    return ItemDetailPane(itemId: itemId, embedded: false);
  }
}
