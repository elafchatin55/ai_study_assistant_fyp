import 'package:flutter/material.dart';
import 'package:ai_study_assistant/utils/constants.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => ProgressPageState();
}

class ProgressPageState extends State<ProgressPage> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Constants.primaryColor,
        elevation: 0,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back, color: Constants.whiteColor, size: 30),
              onPressed: () => Navigator.pop(context),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(Icons.notifications_none, color: Constants.whiteColor, size: 30),
                  onPressed: () {},
                ),
                IconButton(
                  icon: Icon(Icons.person_outline_rounded, color: Constants.whiteColor, size: 30),
                  onPressed: () {},
                ),
              ],
            ),
          ],
        ),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Overall Progress',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            SizedBox(height: screenSize.height * 0.02),
            _buildProgressBar(0.8, 'You have completed 80% of your study Goals this week.', screenSize),
            SizedBox(height: screenSize.height * 0.03),
            Text(
              'Subject Breakdown',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            SizedBox(height: screenSize.height * 0.02),
            _buildProgressBar(0.75, 'Mathematics', screenSize),
            SizedBox(height: screenSize.height * 0.02),
            _buildProgressBar(0.6, 'Science', screenSize),
            SizedBox(height: screenSize.height * 0.02),
            _buildProgressBar(0.4, 'History', screenSize),
            SizedBox(height: screenSize.height * 0.02),
            _buildProgressBar(0.83, 'Language', screenSize),
            SizedBox(height: screenSize.height * 0.03),
            Text(
              'Study Habits',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Column(
              children: [
                _buildStudyHabits('Average study time per day: ', '2.5 hours'),
                _buildStudyHabits('Most productive time: ', 'Morning (8-11 AM)'),
                _buildStudyHabits('Preferred subjects: ', 'Math, Science'),
              ],
            ),
            SizedBox(height: screenSize.height * 0.05),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(context),
      floatingActionButton: FloatingActionButton(
        elevation: 0,
        backgroundColor: Constants.primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
        child: Icon(Icons.home, color: Constants.whiteColor, size: 30),
        onPressed: () {
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }

  Widget _buildStudyHabits(String label, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: Constants.primaryTextColor),
          ),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Constants.primaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(double value, String title, Size screenSize) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Constants.primaryTextColor,
            ),
          ),
          SizedBox(height: screenSize.height * 0.015),
          LinearProgressIndicator(
            value: value,
            minHeight: screenSize.height * 0.01,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation<Color>(Constants.primaryColor),
            borderRadius: BorderRadius.circular(10),
          ),
          SizedBox(height: screenSize.height * 0.01),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Complete', style: TextStyle(fontSize: 10)),
              Text(
                '${(value * 100).toInt()}%',
                style: TextStyle(fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    return BottomNavigationBar(
      iconSize: 28,
      selectedLabelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      unselectedLabelStyle: TextStyle(fontSize: 12),
      elevation: 8,
      type: BottomNavigationBarType.fixed,
      currentIndex: _currentIndex,
      onTap: (index) {
        setState(() {
          _currentIndex = index;
        });
        if (index == 0) Navigator.pushNamed(context, '/progress');
        else if (index == 1) Navigator.pushNamed(context, '/ask_answer_chat');
        else if (index == 2) Navigator.pushNamed(context, '/ask_answer_chat');
        else if (index == 3) Navigator.pushNamed(context, '/schedule');
      },
      selectedItemColor: Constants.primaryColor,
      unselectedItemColor: Constants.secondaryTextColor,
      items: [
        BottomNavigationBarItem(
          icon: Icon(Icons.insert_chart_outlined),
          activeIcon: Icon(Icons.insert_chart),
          label: 'Progress',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.question_mark_rounded),
          activeIcon: Icon(Icons.question_mark_rounded),
          label: 'Ask',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.question_answer_outlined),
          activeIcon: Icon(Icons.question_answer_rounded),
          label: 'Answers',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.calendar_month_outlined),
          activeIcon: Icon(Icons.calendar_month),
          label: 'Schedule',
        ),
      ],
    );
  }
}