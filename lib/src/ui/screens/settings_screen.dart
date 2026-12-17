import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_services.dart';
import '../../domain/models.dart';
import '../../domain/us_states.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _SettingsData {
  _SettingsData(this.profile, this.contacts);
  final RanchProfile profile;
  final List<AgencyContact> contacts;
}

/// Claimant profile, agency contacts, reminders and about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const repoUrl = 'https://github.com/lobojoel2003/Gameloss';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: DataView<_SettingsData>(
        load: (s) async => _SettingsData(
          await s.repository.profile(),
          await s.repository.contacts(),
        ),
        builder: (context, data) => _SettingsBody(data: data),
      ),
    );
  }
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody({required this.data});

  final _SettingsData data;

  Future<void> _toggleReminders(BuildContext context, bool on) async {
    final services = AppScope.of(context);
    if (on && services.notifications.supported) {
      final granted = await services.notifications.requestPermission();
      if (!granted && context.mounted) {
        toast(
          context,
          'Allow notifications in system settings to get reminders.',
        );
      }
    }
    await services.repository.saveProfile(
      data.profile.copyWith(remindersEnabled: on),
    );
    final n = await services.refreshReminders();
    if (context.mounted && on && services.notifications.ready) {
      toast(context, '$n reminders scheduled');
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final p = data.profile;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        const SectionHeader(
          'Claimant',
          padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(p.isEmpty ? 'Add your details' : p.displayName),
            subtitle: Text(
              p.isEmpty
                  ? 'Printed on every claim packet'
                  : [
                      if (p.ownerName != null && p.operationName != null)
                        p.ownerName!,
                      if (p.address != null) p.address!.split('\n').first,
                      if (p.brand != null) 'Brand: ${p.brand}',
                    ].join(' · '),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showFormSheet<void>(
              context,
              title: 'Claimant',
              builder: (_) => _ProfileForm(profile: p),
            ),
          ),
        ),
        SectionHeader(
          'Agency contacts',
          trailing: TextButton.icon(
            onPressed: () => showFormSheet<void>(
              context,
              title: 'Add a contact',
              builder: (_) => _ContactForm(defaultState: p.defaultState),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'),
          ),
        ),
        if (data.contacts.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Add your game warden or damage biologist. Their number shows '
                'on every new loss so you can call from the carcass.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final c in data.contacts)
                  ListTile(
                    leading: CircleAvatar(child: Text(c.stateCode)),
                    title: Text(c.name),
                    subtitle: Text(
                      [
                        if (c.role != null) c.role!,
                        if (c.phone != null) c.phone!,
                      ].join(' · '),
                    ),
                    trailing: c.phone == null
                        ? null
                        : IconButton(
                            tooltip: 'Call',
                            icon: const Icon(Icons.call_outlined),
                            onPressed: () =>
                                launchUrl(Uri(scheme: 'tel', path: c.phone)),
                          ),
                    onTap: () => showFormSheet<void>(
                      context,
                      title: 'Edit contact',
                      builder: (_) => _ContactForm(existing: c),
                    ),
                  ),
              ],
            ),
          ),
        const SectionHeader('Reminders'),
        Card(
          child: SwitchListTile(
            value: p.remindersEnabled && services.notifications.supported,
            onChanged: services.notifications.supported
                ? (v) => _toggleReminders(context, v)
                : null,
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Deadline reminders'),
            subtitle: Text(
              services.notifications.supported
                  ? 'A week, two days and one day before each deadline, and '
                        'on the morning it is due.'
                  : 'Not available on this platform. Countdowns still show '
                        'in the app.',
            ),
          ),
        ),
        const SectionHeader('Your data'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.offline_pin_outlined),
                title: const Text('Stored only on this device'),
                subtitle: Text(
                  'Gameloss works without signal and sends nothing anywhere. '
                  'Data folder: ${services.storage.root.path}',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('Packets folder'),
                subtitle: Text(services.storage.packetsDir.path),
                onTap: () =>
                    launchUrl(Uri.file(services.storage.packetsDir.path)),
              ),
            ],
          ),
        ),
        const SectionHeader('About'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Image.asset(
                  'assets/brand/icon.png',
                  width: 32,
                  height: 32,
                ),
                title: const Text('Gameloss'),
                subtitle: Text('Version ${services.version}'),
              ),
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('Source code'),
                subtitle: const Text('App GPL-3.0 · rule data Apache-2.0'),
                onTap: () => launchUrl(
                  Uri.parse(SettingsScreen.repoUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Open-source licenses'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Gameloss',
                  applicationVersion: services.version,
                  applicationLegalese:
                      'Copyright (C) 2026 Gameloss contributors. Licensed '
                      'under the GNU GPL v3. State rule data is licensed '
                      'under Apache-2.0.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Gameloss keeps records; it does not give legal advice. Rule '
          'summaries can be out of date: confirm deadlines with the agency.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.profile});

  final RanchProfile profile;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  late final _owner = TextEditingController(text: widget.profile.ownerName);
  late final _operation = TextEditingController(
    text: widget.profile.operationName,
  );
  late final _address = TextEditingController(text: widget.profile.address);
  late final _phone = TextEditingController(text: widget.profile.phone);
  late final _email = TextEditingController(text: widget.profile.email);
  late final _brand = TextEditingController(text: widget.profile.brand);
  late String? _state = widget.profile.defaultState;

  @override
  void dispose() {
    for (final c in [_owner, _operation, _address, _phone, _email, _brand]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final p = RanchProfile(
      ownerName: _owner.text,
      operationName: _operation.text,
      address: _address.text,
      phone: _phone.text,
      email: _email.text,
      brand: _brand.text,
      defaultState: _state,
      remindersEnabled: widget.profile.remindersEnabled,
    );
    await AppScope.of(context).repository
        .saveProfile(RanchProfile.fromMap(p.toMap()));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _owner,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Owner name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _operation,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Ranch or farm name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Mailing address'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _brand,
                decoration: const InputDecoration(labelText: 'Brand'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          initialValue: _state,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Usual state'),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('-')),
            for (final e in usStates.entries)
              DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _state = v),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _ContactForm extends StatefulWidget {
  const _ContactForm({this.existing, this.defaultState});

  final AgencyContact? existing;
  final String? defaultState;

  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  late String _state =
      widget.existing?.stateCode ?? widget.defaultState ?? 'WY';
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _role = TextEditingController(
    text: widget.existing?.role ?? 'Game warden',
  );
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _email = TextEditingController(text: widget.existing?.email);

  @override
  void dispose() {
    for (final c in [_name, _role, _phone, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Add a name');
      return;
    }
    await AppScope.of(context).repository.saveContact(
      AgencyContact(
        id: widget.existing?.id,
        stateCode: _state,
        name: _name.text,
        role: _role.text,
        phone: _phone.text,
        email: _email.text,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await AppScope.of(context).repository.deleteContact(widget.existing!.id!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: _state,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'State'),
                items: [
                  for (final s in usStates.keys)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _state = v!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _role,
          decoration: const InputDecoration(labelText: 'Role'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.existing != null)
              TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
                style: TextButton.styleFrom(foregroundColor: Palette.urgent),
              ),
            const Spacer(),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ],
    );
  }
}
