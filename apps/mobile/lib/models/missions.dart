// 하루 세 번 운세 미션(GET /me/missions, POST /me/missions/{slot})

class MissionSlot {
  const MissionSlot(this.slot, this.label, this.hours, this.state, this.points);
  final String slot, label, hours, state; // state: done · open · later · missed
  final int points;
}

class Missions {
  const Missions(this.enabled, this.current, this.slots, this.done, this.allBonus, this.allBonusGot, this.got, this.message);
  final bool enabled, allBonusGot;
  final String? current, message;
  final List<MissionSlot> slots;
  final int done, allBonus, got;

  factory Missions.fromJson(Map<String, dynamic> j) => Missions(
        j['enabled'] as bool? ?? true,
        j['current'] as String?,
        ((j['slots'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .map((e) => MissionSlot(e['slot'] as String, e['label'] as String, e['hours'] as String, e['state'] as String,
                (e['points'] as num).toInt()))
            .toList(),
        (j['done'] as num?)?.toInt() ?? 0,
        (j['all_bonus'] as num?)?.toInt() ?? 0,
        j['all_bonus_got'] as bool? ?? false,
        (j['got'] as num?)?.toInt() ?? 0,
        j['message'] as String?,
      );
}
