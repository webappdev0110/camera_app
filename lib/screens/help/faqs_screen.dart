import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/bottom_nav_bar.dart';

class FAQsScreen extends StatefulWidget {
  const FAQsScreen({super.key});

  @override
  State<FAQsScreen> createState() => _FAQsScreenState();
}

class _FAQsScreenState extends State<FAQsScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;
  int _selectedCategory = 0;
  final Map<int, List<FAQItem>> _faqsByCategory = {
    0: [ // General
      FAQItem(
        question: 'How do I use Syne to take a photo?',
        answer: 'Purchase a roll, then open the Camera screen. Tap the capture button to take photos. You can take up to the number of photos in your roll (5, 15, or 20). No previews - just like a real disposable camera!',
      ),
      FAQItem(
        question: 'Where can I see my developed photos?',
        answer: 'Once your order is delivered and unlocked, you can view all your photos in the "My Images" section. You can also view photos from specific orders in the "My Orders" section.',
      ),
      FAQItem(
        question: 'What is a "film roll" and how do I get more?',
        answer: 'A film roll is a set of photos you can take. You purchase rolls with different photo counts (5, 15, or 20 photos). Once you complete a roll, you can purchase a new one.',
      ),
      FAQItem(
        question: 'Can I import photos from my phone\'s gallery?',
        answer: 'No, Syne is designed to work like a disposable camera. You must take photos using the app\'s camera to maintain the authentic experience.',
      ),
    ],
    1: [ // Camera
      FAQItem(
        question: 'How many photos can I take?',
        answer: 'The number depends on the roll you purchased. You can buy rolls with 5, 15, or 20 photos. Once you reach the limit, you need to complete the roll and purchase a new one.',
      ),
      FAQItem(
        question: 'Can I see my photos before they\'re developed?',
        answer: 'No, just like a real disposable camera, you cannot preview photos. This is part of the authentic experience!',
      ),
      FAQItem(
        question: 'Can I delete a photo I took?',
        answer: 'Yes, you can delete photos from an active roll by going to "My Images" and selecting the photo you want to remove.',
      ),
    ],
    2: [ // Account
      FAQItem(
        question: 'How do I change my email address?',
        answer: 'Go to Profile > Account Settings to update your email address. You may need to verify the new email.',
      ),
      FAQItem(
        question: 'How do I reset my password?',
        answer: 'On the login screen, tap "Forgot Password?" and enter your email address. A password reset link will be sent to your registered email.',
      ),
      FAQItem(
        question: 'Can I delete my account?',
        answer: 'Please contact support through the app or email us at support@synethe.app to request account deletion.',
      ),
    ],
    3: [ // Billing
      FAQItem(
        question: 'What payment methods do you accept?',
        answer: 'We accept all major credit and debit cards through Stripe. Apple Pay and Google Pay are also available.',
      ),
      FAQItem(
        question: 'When will I be charged?',
        answer: 'You are charged immediately when you purchase a roll. Payment is processed securely through Stripe.',
      ),
      FAQItem(
        question: 'Can I get a refund?',
        answer: 'Refunds are handled on a case-by-case basis. Please contact support at support@synethe.app for assistance.',
      ),
    ],
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _selectedCategory = _tabController.index;
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<FAQItem> get _filteredFAQs {
    final faqs = _faqsByCategory[_selectedCategory] ?? [];
    final query = _searchController.text.toLowerCase();
    if (query.isEmpty) return faqs;
    return faqs.where((faq) => 
      faq.question.toLowerCase().contains(query) ||
      faq.answer.toLowerCase().contains(query)
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'FAQs',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search FAQs',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          // Category Tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'General'),
                Tab(text: 'Camera'),
                Tab(text: 'Account'),
                Tab(text: 'Billing'),
              ],
              labelColor: const Color(0xFF007AFF),
              unselectedLabelColor: Colors.grey[600],
              indicatorColor: const Color(0xFF007AFF),
            ),
          ),
          // FAQ List
          Expanded(
            child: _filteredFAQs.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No FAQs found',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Try a different search term',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredFAQs.length,
                    itemBuilder: (context, index) {
                      return _buildFAQItem(_filteredFAQs[index]);
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: ModernBottomNavBar(
        currentIndex: 3,
        onTap: (_) {},
      ),
    );
  }

  Widget _buildFAQItem(FAQItem faq) {
    return _FAQItemWidget(faq: faq);
  }
}

class _FAQItemWidget extends StatefulWidget {
  final FAQItem faq;

  const _FAQItemWidget({required this.faq});

  @override
  State<_FAQItemWidget> createState() => _FAQItemWidgetState();
}

class _FAQItemWidgetState extends State<_FAQItemWidget> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.faq.question,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Icon(
                    _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: Colors.grey[600],
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                widget.faq.answer,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FAQItem {
  final String question;
  final String answer;

  FAQItem({required this.question, required this.answer});
}

