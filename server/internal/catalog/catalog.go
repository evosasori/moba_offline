package catalog

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
)

type HeroStats struct {
	MaxHP     float64 `json:"max_hp"`
	MaxMana   float64 `json:"max_mana"`
	PhysAtk   float64 `json:"phys_atk"`
	MagicPwr  float64 `json:"magic_pwr"`
	Armor     float64 `json:"armor"`
	MagicRes  float64 `json:"magic_res"`
	MoveSpd   float64 `json:"move_spd"`
	AtkSpd    float64 `json:"atk_spd"`
	AtkRange  float64 `json:"atk_range"`
}

type HeroGrowth struct {
	MaxHP    float64 `json:"max_hp"`
	MaxMana  float64 `json:"max_mana"`
	PhysAtk  float64 `json:"phys_atk"`
	MagicPwr float64 `json:"magic_pwr"`
	Armor    float64 `json:"armor"`
	MagicRes float64 `json:"magic_res"`
	AtkSpd   float64 `json:"atk_spd"`
}

type SkillDef struct {
	ID           string  `json:"id"`
	Slot         int     `json:"slot"`
	Name         string  `json:"name"`
	Desc         string  `json:"desc"`
	Cooldown     float64 `json:"cooldown"`
	ManaCost     float64 `json:"mana_cost"`
	BaseDmg      float64 `json:"base_dmg"`
	ScalingStat  string  `json:"scaling_stat"`
	ScalingRatio float64 `json:"scaling_ratio"`
	Range        float64 `json:"range"`
	Radius       float64 `json:"radius"`
	EffectType   string  `json:"effect_type"`
}

type HeroDef struct {
	ID             string     `json:"id"`
	Name           string     `json:"name"`
	Title          string     `json:"title"`
	Role           string     `json:"role"`
	Lane           string     `json:"lane"`
	AttackType     string     `json:"attack_type"`
	PriceBP        int        `json:"price_bp"`
	PriceDiamonds  int        `json:"price_diamonds"`
	OwnedDefault   bool       `json:"owned_default"`
	BaseStats      HeroStats  `json:"base_stats"`
	Growth         HeroGrowth `json:"growth"`
	DefaultBuild   []string   `json:"default_build"`
	DefaultEmblem  string     `json:"default_emblem"`
	DefaultSpell   string     `json:"default_spell"`
	Skills         []SkillDef `json:"skills"`
}

type SkinColors struct {
	Primary   string `json:"primary"`
	Secondary string `json:"secondary"`
	Accent    string `json:"accent"`
	Emissive  string `json:"emissive"`
}

type SkinDef struct {
	ID            string     `json:"id"`
	HeroID        string     `json:"hero_id"`
	Name          string     `json:"name"`
	Tier          string     `json:"tier"`
	PriceBP       int        `json:"price_bp"`
	PriceDiamonds int        `json:"price_diamonds"`
	OwnedDefault  bool       `json:"owned_default"`
	MeshStyle     string     `json:"mesh_style"`
	Colors        SkinColors `json:"colors"`
}

type ItemStats struct {
	PhysAtk   float64 `json:"phys_atk"`
	MagicPwr  float64 `json:"magic_pwr"`
	MaxHP     float64 `json:"max_hp"`
	Armor     float64 `json:"armor"`
	MoveSpd   float64 `json:"move_spd"`
	AtkSpd    float64 `json:"atk_spd"`
	CDR       float64 `json:"cdr"`
	Lifesteal float64 `json:"lifesteal"`
}

type ItemDef struct {
	ID          string    `json:"id"`
	Name        string    `json:"name"`
	Category    string    `json:"category"`
	Cost        int       `json:"cost"`
	Stats       ItemStats `json:"stats"`
	PassiveName string    `json:"passive_name"`
	PassiveDesc string    `json:"passive_desc"`
	IconColor   string    `json:"icon_color"`
}

type TalentDef struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	Desc string `json:"desc"`
}

type EmblemTalents struct {
	Tier1 []TalentDef `json:"tier1"`
	Tier2 []TalentDef `json:"tier2"`
	Tier3 []TalentDef `json:"tier3"`
}

type EmblemDef struct {
	ID        string             `json:"id"`
	Name      string             `json:"name"`
	Desc      string             `json:"desc"`
	Color     string             `json:"color"`
	BaseStats map[string]float64 `json:"base_stats"`
	Talents   EmblemTalents      `json:"talents"`
}

type SpellDef struct {
	ID         string  `json:"id"`
	Name       string  `json:"name"`
	Cooldown   float64 `json:"cooldown"`
	Desc       string  `json:"desc"`
	EffectType string  `json:"effect_type"`
	IconColor  string  `json:"icon_color"`
}

type Catalog struct {
	Heroes  []HeroDef   `json:"heroes"`
	Skins   []SkinDef   `json:"skins"`
	Items   []ItemDef   `json:"items"`
	Emblems []EmblemDef `json:"emblems"`
	Spells  []SpellDef  `json:"spells"`

	HeroByID   map[string]HeroDef   `json:"-"`
	SkinByID   map[string]SkinDef   `json:"-"`
	ItemByID   map[string]ItemDef   `json:"-"`
	EmblemByID map[string]EmblemDef `json:"-"`
	SpellByID  map[string]SpellDef  `json:"-"`
}

func Load(dir string) (*Catalog, error) {
	cat := &Catalog{
		HeroByID:   make(map[string]HeroDef),
		SkinByID:   make(map[string]SkinDef),
		ItemByID:   make(map[string]ItemDef),
		EmblemByID: make(map[string]EmblemDef),
		SpellByID:  make(map[string]SpellDef),
	}

	if err := readJSON(filepath.Join(dir, "heroes.json"), &cat.Heroes); err != nil {
		return nil, fmt.Errorf("load heroes.json: %w", err)
	}
	if err := readJSON(filepath.Join(dir, "skins.json"), &cat.Skins); err != nil {
		return nil, fmt.Errorf("load skins.json: %w", err)
	}
	if err := readJSON(filepath.Join(dir, "items.json"), &cat.Items); err != nil {
		return nil, fmt.Errorf("load items.json: %w", err)
	}
	if err := readJSON(filepath.Join(dir, "emblems.json"), &cat.Emblems); err != nil {
		return nil, fmt.Errorf("load emblems.json: %w", err)
	}
	if err := readJSON(filepath.Join(dir, "spells.json"), &cat.Spells); err != nil {
		return nil, fmt.Errorf("load spells.json: %w", err)
	}

	if len(cat.Heroes) == 0 || len(cat.Skins) == 0 || len(cat.Items) == 0 || len(cat.Emblems) == 0 || len(cat.Spells) == 0 {
		return nil, fmt.Errorf("catalog directory %s has empty dataset", dir)
	}

	for _, item := range cat.Items {
		if item.ID == "" {
			return nil, fmt.Errorf("item missing id")
		}
		cat.ItemByID[item.ID] = item
	}
	for _, emb := range cat.Emblems {
		if emb.ID == "" {
			return nil, fmt.Errorf("emblem missing id")
		}
		cat.EmblemByID[emb.ID] = emb
	}
	for _, sp := range cat.Spells {
		if sp.ID == "" {
			return nil, fmt.Errorf("spell missing id")
		}
		cat.SpellByID[sp.ID] = sp
	}
	for _, h := range cat.Heroes {
		if h.ID == "" {
			return nil, fmt.Errorf("hero missing id")
		}
		if _, ok := cat.EmblemByID[h.DefaultEmblem]; !ok {
			return nil, fmt.Errorf("hero %s references unknown default_emblem %s", h.ID, h.DefaultEmblem)
		}
		if _, ok := cat.SpellByID[h.DefaultSpell]; !ok {
			return nil, fmt.Errorf("hero %s references unknown default_spell %s", h.ID, h.DefaultSpell)
		}
		for _, itemID := range h.DefaultBuild {
			if _, ok := cat.ItemByID[itemID]; !ok {
				return nil, fmt.Errorf("hero %s references unknown default_build item %s", h.ID, itemID)
			}
		}
		cat.HeroByID[h.ID] = h
	}
	for _, s := range cat.Skins {
		if s.ID == "" {
			return nil, fmt.Errorf("skin missing id")
		}
		if _, ok := cat.HeroByID[s.HeroID]; !ok {
			return nil, fmt.Errorf("skin %s references unknown hero_id %s", s.ID, s.HeroID)
		}
		cat.SkinByID[s.ID] = s
	}

	return cat, nil
}

func readJSON(path string, dst any) error {
	raw, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	return json.Unmarshal(raw, dst)
}
