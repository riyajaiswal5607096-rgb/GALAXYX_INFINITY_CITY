class_name AbilityFactory
extends RefCounted
## Instantiates and binds the matching HeroAbility component for a HeroCharacter.


static func attach_ability(hero: HeroCharacter) -> HeroAbility:
	if not hero:
		return null
	var ability_id := hero.hero_profile.ability_id if hero.hero_profile else "energy_blast"
	var ability: HeroAbility = null
	match ability_id:
		"energy_blast":
			ability = AbilityEnergyBlast.new()
		"thunder_strike":
			ability = AbilityThunderStrike.new()
		"frost_shield":
			ability = AbilityFrostShield.new()
		"shadow_cloak":
			ability = AbilityShadowCloak.new()
		_:
			ability = AbilityEnergyBlast.new()

	ability.name = "HeroAbility"
	ability.hero = hero
	hero.add_child(ability)
	hero.register_ability(ability)
	return ability
