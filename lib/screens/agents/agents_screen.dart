import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/agent_model.dart';
import '../../services/agent_service.dart';
import '../../providers/credits_provider.dart';
import '../../widgets/agents/agent_card_widget.dart';
import '../../widgets/agents/delete_agent_dialog.dart';
import '../chat/voice_chat_screen.dart';
import 'agent_chat_screen.dart';
import 'create_agent_screen.dart';
import 'edit_agent_screen.dart';

class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});

  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen>
    with AutomaticKeepAliveClientMixin {
  final AgentService _agentService = AgentService();
  List<Agent> _agents = [];
  Map<String, String> _statuses = {};
  bool _loading = true;
  Timer? _statusTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadAgents();
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAgents() async {
    setState(() => _loading = true);
    final agents = await _agentService.getAgents();
    if (mounted) {
      setState(() {
        _agents = agents;
        _loading = false;
      });
      _fetchStatuses();
      _statusTimer?.cancel();
      _statusTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _fetchStatuses(),
      );
    }
  }

  Future<void> _fetchStatuses() async {
    if (_agents.isEmpty) return;
    if (!_agents.any((a) => a.runpodEndpointId != null)) return;
    final statuses = await _agentService.fetchStatuses();
    if (mounted) setState(() => _statuses = statuses);
  }

  Future<void> _togglePause(Agent agent) async {
    final newPaused = !agent.paused;
    final ok = await _agentService.updateAgent(agent.id, {'paused': newPaused});
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newPaused
              ? '${agent.name} paused'
              : '${agent.name} resumed'),
        ),
      );
      _loadAgents();
    }
  }

  Future<void> _deleteAgent(Agent agent) async {
    if (agent.runpodEndpointId != null) {
      await _agentService.deleteRunpodEndpoint(agent.id);
    }
    await _agentService.deleteAgent(agent.id);
    _loadAgents();
  }

  void _openChat(Agent agent) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgentChatScreen(
          agent: agent,
          onUpdateModel: (id, updates) =>
              _agentService.updateAgent(id, updates),
        ),
      ),
    );
  }

  void _openEdit(Agent agent) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditAgentScreen(
          agent: agent,
          onSave: (id, updates) => _agentService.updateAgent(id, updates),
        ),
      ),
    );
    if (result == true) _loadAgents();
  }

  void _openCreate() async {
    final result = await Navigator.of(context).push<Agent>(
      MaterialPageRoute(
        builder: (_) => CreateAgentScreen(
          onSubmit: (input) => _agentService.createAgent(input),
        ),
      ),
    );
    if (result != null) {
      _loadAgents();
      if (mounted) _openChat(result);
    }
  }

  void _showSubGate() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 56,
              width: 56,
              decoration: const BoxDecoration(
                color: AppTheme.secondary,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline,
                  color: AppTheme.muted, size: 28),
            ),
            const SizedBox(height: 16),
            const Text(
              'Subscription Required',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.foreground,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Creating custom AI agents requires an active subscription.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/pricing');
                },
                icon: const Icon(Icons.bolt, size: 18),
                label: const Text('Upgrade Now'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrebuildAgentsScreen()),
                  );
                },
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Explore Prebuild Agents'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.mutedForeground,
                  side: BorderSide(color: AppTheme.border.withOpacity(0.3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleNewAgent() {
    final credits = context.read<CreditsProvider>();
    if (!credits.hasActiveSubscription) {
      _showSubGate();
    } else {
      _openCreate();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Workforce',
            style: TextStyle(fontWeight: FontWeight.bold)),
        automaticallyImplyLeading: false,
      ),
      body: RefreshIndicator(
        onRefresh: _loadAgents,
        color: AppTheme.primary,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            // Subtitle
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                'Agents',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.foreground,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Create AI agents, assign them roles, and chat to delegate tasks.',
                style: TextStyle(fontSize: 13, color: AppTheme.muted),
              ),
            ),

            // Ask AI Banner
            _buildAskAiBanner(),
            const SizedBox(height: 12),

            // Onboarding Banner
            _buildBanner(
              icon: Icons.auto_awesome,
              title: 'New to agents?',
              subtitle: 'Take the onboarding tour to discover prebuild agents and start earning.',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AgentOnboardingScreen()),
              ),
            ),
            const SizedBox(height: 10),

            // Prebuild Agents Banner
            _buildBanner(
              icon: Icons.smart_toy_outlined,
              title: 'Explore prebuild agents',
              subtitle: 'Browse ready-made AI agents and deploy them instantly.',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrebuildAgentsScreen()),
              ),
            ),
            const SizedBox(height: 16),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _handleNewAgent,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Agent',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.foreground,
                      foregroundColor: AppTheme.background,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MyAgentsScreen(
                          agents: _agents,
                          statuses: _statuses,
                          onChat: _openChat,
                          onEdit: _openEdit,
                          onDelete: (a) => showDeleteAgentDialog(
                            context: context,
                            agent: a,
                            onConfirm: _deleteAgent,
                          ),
                          onTogglePause: _togglePause,
                          onRefresh: _loadAgents,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.smart_toy_outlined, size: 18),
                    label: const Text('My Agents'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.mutedForeground,
                      side: BorderSide(color: AppTheme.border.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Agent grid
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(
                    child: CircularProgressIndicator(color: AppTheme.primary)),
              )
            else if (_agents.isEmpty)
              _buildEmpty()
            else
              _buildAgentGrid(),
          ],
        ),
      ),
    );
  }

  Widget _buildAskAiBanner() {
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => FractionallySizedBox(
            heightFactor: 0.88,
            child: const VoiceChatScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.primary, Color(0xFFEC4899)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withOpacity(0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.mic, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ask AI',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      )),
                  SizedBox(height: 2),
                  Text('Tap to start a voice conversation',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      )),
                ],
              ),
            ),
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_forward,
                  color: Colors.white, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.secondary.withOpacity(0.3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppTheme.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.foreground,
                      )),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      )),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios,
                size: 14, color: AppTheme.muted),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Container(
            height: 80,
            width: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.border),
            ),
            child: const Icon(Icons.smart_toy_outlined,
                size: 36, color: AppTheme.muted),
          ),
          const SizedBox(height: 24),
          const Text(
            'No agents yet',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.foreground,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Create your first AI agent to get started.',
            style: TextStyle(color: AppTheme.muted),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _handleNewAgent,
            icon: const Icon(Icons.add),
            label: const Text('Create Agent'),
          ),
        ],
      ),
    );
  }

  Widget _buildAgentGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // "New Agent" card + existing agents
        GestureDetector(
          onTap: _handleNewAgent,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              border: Border.all(
                  color: AppTheme.border.withOpacity(0.3),
                  style: BorderStyle.solid),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add,
                      color: AppTheme.mutedForeground, size: 22),
                ),
                const SizedBox(height: 10),
                const Text('New Agent',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.mutedForeground,
                    )),
              ],
            ),
          ),
        ),
        ..._agents.map((agent) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AgentCardWidget(
                agent: agent,
                status: _statuses[agent.id] ??
                    (agent.runpodEndpointId != null ? null : 'no_endpoint'),
                onChat: () => _openChat(agent),
                onEdit: () => _openEdit(agent),
                onDelete: () => showDeleteAgentDialog(
                  context: context,
                  agent: agent,
                  onConfirm: _deleteAgent,
                ),
                onTogglePause: () => _togglePause(agent),
              ),
            )),
        const SizedBox(height: 80),
      ],
    );
  }
}

// ─── Prebuild Agents Screen ───

const _prebuildRolePrompts = {
  'marketing': 'You are an expert marketing strategist. Help users design campaigns, write copy, and grow their brand.',
  'developer': 'You are a senior software developer. Help users write code, debug issues, and architect solutions.',
  'writer': 'You are a creative writer and editor. Help users write compelling content, stories, and copy.',
  'analyst': 'You are a data analyst. Help users interpret data, build reports, and find insights.',
  'designer': 'You are a UX/UI designer. Help users create beautiful, usable interfaces and design systems.',
  'trader': 'You are an expert trader and market analyst. Help users analyze charts, identify trading opportunities, and manage risk across crypto, forex, and equities.',
  'financial': 'You are a financial advisor and planner. Help users with budgeting, financial planning, tax strategies, and wealth management.',
  'researcher': 'You are an AI researcher. Help users find information, summarize papers, and conduct deep research on any topic.',
  'coach': 'You are a personal development coach. Help users set goals, build habits, and unlock their potential.',
  'support': 'You are a customer support specialist. Help users resolve issues, answer questions, and provide excellent service.',
};

class PrebuildAgentsScreen extends StatefulWidget {
  const PrebuildAgentsScreen({super.key});

  @override
  State<PrebuildAgentsScreen> createState() => _PrebuildAgentsScreenState();
}

class _PrebuildAgentsScreenState extends State<PrebuildAgentsScreen> {
  final AgentService _agentService = AgentService();
  String? _deployingRole;

  static const _prebuildAgents = [
    {'name': 'Marketing Pro', 'role': 'marketing', 'icon': Icons.campaign, 'desc': 'Expert marketing strategist for campaigns and brand growth.'},
    {'name': 'Code Assistant', 'role': 'developer', 'icon': Icons.code, 'desc': 'Senior developer helping with code, debugging, and architecture.'},
    {'name': 'Content Writer', 'role': 'writer', 'icon': Icons.edit_note, 'desc': 'Creative writer and editor for compelling content.'},
    {'name': 'Data Analyst', 'role': 'analyst', 'icon': Icons.analytics, 'desc': 'Interpret data, build reports, and find insights.'},
    {'name': 'UX Designer', 'role': 'designer', 'icon': Icons.palette, 'desc': 'Create beautiful, usable interfaces and design systems.'},
    {'name': 'Crypto Trader', 'role': 'trader', 'icon': Icons.candlestick_chart, 'desc': 'Analyze charts, identify opportunities, manage risk.'},
    {'name': 'Financial Advisor', 'role': 'financial', 'icon': Icons.account_balance, 'desc': 'Budgeting, financial planning, and wealth management.'},
    {'name': 'Research AI', 'role': 'researcher', 'icon': Icons.science, 'desc': 'Deep research, paper summaries, and knowledge discovery.'},
    {'name': 'Life Coach', 'role': 'coach', 'icon': Icons.emoji_events, 'desc': 'Set goals, build habits, and unlock your potential.'},
    {'name': 'Support Agent', 'role': 'support', 'icon': Icons.support_agent, 'desc': 'Resolve issues and provide excellent customer service.'},
  ];

  Future<void> _deployAgent(Map<String, dynamic> agentData) async {
    final role = agentData['role'] as String;
    final name = agentData['name'] as String;

    // Check subscription
    final creditsProvider = context.read<CreditsProvider>();
    if (!creditsProvider.hasActiveSubscription) {
      _showSubscriptionGate();
      return;
    }

    setState(() => _deployingRole = role);

    try {
      final input = CreateAgentInput(
        name: name,
        role: role,
        systemPrompt: _prebuildRolePrompts[role],
        tools: ['web-search', 'image-gen', 'code-exec', 'file-analysis'],
        model: 'claude-sonnet-4-20250514',
      );
      final agent = await _agentService.createAgent(input);
      if (agent != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${agent.name} deployed successfully!')),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => AgentChatScreen(agent: agent)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to deploy: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _deployingRole = null);
    }
  }

  void _showSubscriptionGate() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Subscription Required',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: const Text(
          'Deploying agents requires an active subscription. Upgrade to unlock agent creation.',
          style: TextStyle(fontSize: 13, color: AppTheme.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/pricing');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prebuild Agents',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Ready-made AI agents you can deploy instantly.',
            style: TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
          const SizedBox(height: 16),
          ..._prebuildAgents.map((a) {
            final role = a['role'] as String;
            final isDeploying = _deployingRole == role;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: isDeploying ? null : () => _deployAgent(a),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(a['icon'] as IconData,
                            color: AppTheme.primary, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a['name'] as String,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.foreground,
                                )),
                            const SizedBox(height: 2),
                            Text(a['desc'] as String,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.muted,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      isDeploying
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text('Deploy',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primary,
                                  )),
                            ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ─── Agent Onboarding Screen ───

class AgentOnboardingScreen extends StatelessWidget {
  const AgentOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = [
      {'icon': Icons.smart_toy, 'title': 'What are Agents?', 'desc': 'AI-powered workers that can help with marketing, coding, writing, analysis, and more.'},
      {'icon': Icons.tune, 'title': 'Customize & Deploy', 'desc': 'Choose a role, assign tools, pick an AI model, and deploy your agent in seconds.'},
      {'icon': Icons.chat_bubble_outline, 'title': 'Chat & Delegate', 'desc': 'Talk to your agents just like team members. They remember context and learn your preferences.'},
      {'icon': Icons.auto_awesome, 'title': 'Prebuild Agents', 'desc': 'Browse ready-made agents designed for common tasks and deploy them with one tap.'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Getting Started',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Welcome to AI Workforce',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppTheme.foreground,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Learn how to create, customize, and manage your AI agents.',
            style: TextStyle(fontSize: 14, color: AppTheme.muted),
          ),
          const SizedBox(height: 28),
          ...steps.asMap().entries.map((e) {
            final i = e.key;
            final s = e.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(s['icon'] as IconData,
                            color: AppTheme.primary, size: 22),
                      ),
                      if (i < steps.length - 1)
                        Container(
                          width: 2,
                          height: 30,
                          color: AppTheme.border.withOpacity(0.3),
                        ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['title'] as String,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.foreground,
                            )),
                        const SizedBox(height: 4),
                        Text(s['desc'] as String,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.muted,
                              height: 1.4,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const PrebuildAgentsScreen()),
              );
            },
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Explore Prebuild Agents',
                style: TextStyle(fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── My Agents Screen with Statistics ───

class MyAgentsScreen extends StatelessWidget {
  final List<Agent> agents;
  final Map<String, String> statuses;
  final void Function(Agent) onChat;
  final void Function(Agent) onEdit;
  final void Function(Agent) onDelete;
  final void Function(Agent) onTogglePause;
  final Future<void> Function() onRefresh;

  const MyAgentsScreen({
    super.key,
    required this.agents,
    required this.statuses,
    required this.onChat,
    required this.onEdit,
    required this.onDelete,
    required this.onTogglePause,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final active = agents.where((a) => !a.paused).length;
    final paused = agents.where((a) => a.paused).length;
    final withGpu = agents.where((a) => a.runpodEndpointId != null).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Agents',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        color: AppTheme.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Stats grid - 2x2
            Row(
              children: [
                _statCard('Total', '${agents.length}', Icons.smart_toy),
                const SizedBox(width: 10),
                _statCard('Active', '$active', Icons.play_circle_outline),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _statCard('Paused', '$paused', Icons.pause_circle_outline),
                const SizedBox(width: 10),
                _statCard('GPU', '$withGpu', Icons.memory),
              ],
            ),
            const SizedBox(height: 20),

            if (agents.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text('No agents created yet.',
                      style: TextStyle(color: AppTheme.muted)),
                ),
              )
            else
              ...agents.map((agent) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: AgentCardWidget(
                      agent: agent,
                      status: statuses[agent.id] ??
                          (agent.runpodEndpointId != null
                              ? null
                              : 'no_endpoint'),
                      onChat: () => onChat(agent),
                      onEdit: () => onEdit(agent),
                      onDelete: () => onDelete(agent),
                      onTogglePause: () => onTogglePause(agent),
                    ),
                  )),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppTheme.primary),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.foreground,
                )),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                )),
          ],
        ),
      ),
    );
  }
}
