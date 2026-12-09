import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ren_app/services/notification_service.dart';

class Alerts extends StatefulWidget {
  const Alerts ({super.key});

  @override
  State<Alerts> createState () => _AlertsState ();
}

class _AlertsState extends State<Alerts> {
  Future<void> _markAllAsRead () async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final snap = await FirebaseFirestore.instance
        .collection ('users')
        .doc (uid)
        .collection ('notifications')
        .where ('isRead', isEqualTo: false)
        .get ();

    final batch = FirebaseFirestore.instance.batch ();
    for (final doc in snap.docs) {
      batch.update (doc.reference, {'isRead': true});
    }
    await batch.commit ();
  }

  Future<void> _markAsRead (String docId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance
        .collection ('users')
        .doc (uid)
        .collection ('notifications')
        .doc (docId)
        .update ({'isRead': true});
  }

  Future<void> _deleteNotification (String docId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance
        .collection ('users')
        .doc (uid)
        .collection ('notifications')
        .doc (docId)
        .delete ();
  }

  String _formatTime (Timestamp? ts) {
    if (ts == null) return 'Just now';
    final dt = ts.toDate ();
    final diff = DateTime.now ().difference (dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  IconData _iconForType (String type) {
    switch (type) {
      case 'out_of_stock':
        return Icons.error_outline_rounded;
      case 'low_stock':
        return Icons.warning_amber_rounded;
      default:
        return Icons.campaign_rounded;
    }
  }

  Color _colorForType (String type) {
    switch (type) {
      case 'out_of_stock':
        return const Color (0xFFDC2626);
      case 'low_stock':
        return const Color (0xFFD97706);
      default:
        return const Color (0xFFE5412A);
    }
  }

  String _badgeForType (String type) {
    switch (type) {
      case 'out_of_stock':
        return 'OUT OF STOCK';
      case 'low_stock':
        return 'LOW STOCK';
      default:
        return 'BROADCAST';
    }
  }

  @override
  Widget build (BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold (
      backgroundColor: const Color (0xFFF7F9FD),
      appBar: AppBar (
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton (
          icon: const Icon (
            Icons.arrow_back_ios_new_rounded,
            color: Color (0xFF1E293B),
            size: 20,
          ),
          onPressed: () => Navigator.pop (context),
        ),
        title: const Text (
          'Alerts & Notifications',
          style: TextStyle (
            color: Color (0xFF1E293B),
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          TextButton (
            onPressed: _markAllAsRead,
            child: const Text (
              'Mark all read',
              style: TextStyle (
                color: Color (0xFFE5412A),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Column (
        children: [
          // Quick Test Notification Banner
          Container (
            margin: const EdgeInsets.fromLTRB (16, 14, 16, 8),
            padding: const EdgeInsets.symmetric (horizontal: 14, vertical: 12),
            decoration: BoxDecoration (
              gradient: const LinearGradient (
                colors: [Color (0xFFF25A44), Color (0xFFE5412A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular (16),
              boxShadow: [
                BoxShadow (
                  color: const Color (0xFFE5412A).withValues (alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset (0, 4),
                ),
              ],
            ),
            child: Row (
              children: [
                Container (
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration (
                    color: Colors.white.withValues (alpha: 0.2),
                    borderRadius: BorderRadius.circular (12),
                  ),
                  child: const Icon (
                    Icons.notifications_active_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox (width: 12),
                const Expanded (
                  child: Column (
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text (
                        'Automated & Broadcast Alerts',
                        style: TextStyle (
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox (height: 2),
                      Text (
                        'Auto-triggers when stock hits 5 or below.',
                        style: TextStyle (
                          color: Color (0xFFFFE4DF),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox (width: 8),
                ElevatedButton (
                  style: ElevatedButton.styleFrom (
                    backgroundColor: Colors.white,
                    foregroundColor: const Color (0xFFE5412A),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric (
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder (
                      borderRadius: BorderRadius.circular (12),
                    ),
                  ),
                  onPressed: () async {
                    await NotificationService.instance.sendTestNotification ();
                  },
                  child: const Text (
                    'Test',
                    style: TextStyle (
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Notifications List
          Expanded (
            child: uid == null
                ? const Center (
                    child: Text (
                      'Please sign in to view notifications.',
                      style: TextStyle (color: Color (0xFF64748B)),
                    ),
                  )
                : StreamBuilder<QuerySnapshot> (
                    stream: FirebaseFirestore.instance
                        .collection ('users')
                        .doc (uid)
                        .collection ('notifications')
                        .orderBy ('createdAt', descending: true)
                        .snapshots (),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center (
                          child: CircularProgressIndicator (
                            color: Color (0xFFE5412A),
                          ),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return Center (
                          child: Padding (
                            padding: const EdgeInsets.all (32),
                            child: Column (
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container (
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration (
                                    color: const Color (0xFFE5412A)
                                        .withValues (alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon (
                                    Icons.notifications_none_rounded,
                                    color: Color (0xFFE5412A),
                                    size: 34,
                                  ),
                                ),
                                const SizedBox (height: 16),
                                const Text (
                                  'No alerts yet',
                                  style: TextStyle (
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Color (0xFF1E293B),
                                  ),
                                ),
                                const SizedBox (height: 6),
                                const Text (
                                  'Low-stock alerts and broadcast updates will appear here automatically.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle (
                                    fontSize: 13,
                                    color: Color (0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView.separated (
                        padding: const EdgeInsets.fromLTRB (16, 8, 16, 24),
                        itemCount: docs.length,
                        separatorBuilder: (_, _) => const SizedBox (height: 10),
                        itemBuilder: (context, index) {
                          final doc = docs[index];
                          final data =
                              (doc.data () as Map<String, dynamic>?) ?? {};
                          final title =
                              data['title']?.toString () ?? 'Notification';
                          final body = data['body']?.toString () ?? '';
                          final type =
                              data['type']?.toString () ?? 'broadcast';
                          final isRead = data['isRead'] == true;
                          final createdAt = data['createdAt'] as Timestamp?;
                          final accentColor = _colorForType (type);

                          return Dismissible (
                            key: ValueKey (doc.id),
                            direction: DismissDirection.endToStart,
                            onDismissed: (_) => _deleteNotification (doc.id),
                            background: Container (
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only (right: 20),
                              decoration: BoxDecoration (
                                color: const Color (0xFFDC2626),
                                borderRadius: BorderRadius.circular (16),
                              ),
                              child: const Icon (
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                              ),
                            ),
                            child: InkWell (
                              borderRadius: BorderRadius.circular (16),
                              onTap: () {
                                if (!isRead) _markAsRead (doc.id);
                              },
                              child: Container (
                                padding: const EdgeInsets.all (14),
                                decoration: BoxDecoration (
                                  color: isRead
                                      ? Colors.white
                                      : const Color (0xFFFFF7F5),
                                  borderRadius: BorderRadius.circular (16),
                                  border: Border.all (
                                    color: isRead
                                        ? const Color (0xFFE2E8F0)
                                        : accentColor.withValues (alpha: 0.35),
                                  ),
                                  boxShadow: [
                                    BoxShadow (
                                      color: Colors.black.withValues (
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset (0, 2),
                                    ),
                                  ],
                                ),
                                child: Row (
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container (
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration (
                                        color: accentColor.withValues (
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular (
                                          12,
                                        ),
                                      ),
                                      child: Icon (
                                        _iconForType (type),
                                        color: accentColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox (width: 12),
                                    Expanded (
                                      child: Column (
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row (
                                            children: [
                                              Container (
                                                padding:
                                                    const EdgeInsets.symmetric (
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration (
                                                  color: accentColor
                                                      .withValues (alpha: 0.12),
                                                  borderRadius:
                                                      BorderRadius.circular (6),
                                                ),
                                                child: Text (
                                                  _badgeForType (type),
                                                  style: TextStyle (
                                                    color: accentColor,
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.4,
                                                  ),
                                                ),
                                              ),
                                              const Spacer (),
                                              Text (
                                                _formatTime (createdAt),
                                                style: const TextStyle (
                                                  fontSize: 11,
                                                  color: Color (0xFF94A3B8),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              if (!isRead) ...[
                                                const SizedBox (width: 6),
                                                Container (
                                                  width: 7,
                                                  height: 7,
                                                  decoration: BoxDecoration (
                                                    color: accentColor,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox (height: 6),
                                          Text (
                                            title,
                                            style: const TextStyle (
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: Color (0xFF1E293B),
                                            ),
                                          ),
                                          const SizedBox (height: 3),
                                          Text (
                                            body,
                                            style: const TextStyle (
                                              fontSize: 12.5,
                                              color: Color (0xFF64748B),
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
