package store

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"moba-offline/server/internal/catalog"

	_ "modernc.org/sqlite"
)

var (
	ErrNotFound          = errors.New("resource not found")
	ErrAlreadyOwned      = errors.New("item already owned")
	ErrInsufficientFunds = errors.New("insufficient funds")
	ErrInvalidInput      = errors.New("invalid input")
)

type Profile struct {
	ID             int    `json:"id"`
	Nickname       string `json:"nickname"`
	Level          int    `json:"level"`
	XP             int    `json:"xp"`
	RankTier       string `json:"rank_tier"`
	AvatarID       string `json:"avatar_id"`
	FrameID        string `json:"frame_id"`
	BP             int    `json:"bp"`
	Tickets        int    `json:"tickets"`
	Diamonds       int    `json:"diamonds"`
	ShowcaseHeroID string `json:"showcase_hero_id"`
	ShowcaseSkinID string `json:"showcase_skin_id"`
	UpdatedAt      string `json:"updated_at"`
}

type BuildPreset struct {
	Name  string   `json:"name"`
	Items []string `json:"items"`
}

type Preparation struct {
	HeroID         string        `json:"hero_id"`
	EmblemID       string        `json:"emblem_id"`
	Talent1ID      string        `json:"talent1_id"`
	Talent2ID      string        `json:"talent2_id"`
	Talent3ID      string        `json:"talent3_id"`
	SpellID        string        `json:"spell_id"`
	ActiveBuildIdx int           `json:"active_build_idx"`
	Builds         []BuildPreset `json:"builds"`
}

type MatchRecord struct {
	ID          int64  `json:"id"`
	Mode        string `json:"mode"`
	Difficulty  string `json:"difficulty"`
	HeroID      string `json:"hero_id"`
	SkinID      string `json:"skin_id"`
	Result      string `json:"result"`
	Kills       int    `json:"kills"`
	Deaths      int    `json:"deaths"`
	Assists     int    `json:"assists"`
	Gold        int    `json:"gold"`
	DamageDealt int    `json:"damage_dealt"`
	DurationSec int    `json:"duration_sec"`
	MVP         bool   `json:"mvp"`
	CreatedAt   string `json:"created_at"`
}

type MatchReward struct {
	BPGained      int  `json:"bp_gained"`
	XPGained      int  `json:"xp_gained"`
	TicketsGained int  `json:"tickets_gained"`
	LeveledUp     bool `json:"leveled_up"`
}

type BootstrapData struct {
	Profile      Profile                `json:"profile"`
	OwnedHeroes  []string               `json:"owned_heroes"`
	OwnedSkins   []string               `json:"owned_skins"`
	Preparations map[string]Preparation `json:"preparations"`
	MatchHistory []MatchRecord          `json:"match_history"`
	Catalog      *catalog.Catalog       `json:"catalog"`
}

type Store struct {
	db  *sql.DB
	cat *catalog.Catalog
}

func Open(dbPath string, cat *catalog.Catalog) (*Store, error) {
	if dbPath != ":memory:" {
		if err := os.MkdirAll(filepath.Dir(dbPath), 0o755); err != nil {
			return nil, fmt.Errorf("create db dir: %w", err)
		}
	}

	dsn := dbPath
	if !strings.Contains(dsn, "?") && dbPath != ":memory:" {
		dsn += "?_pragma=journal_mode(WAL)&_pragma=busy_timeout(5000)&_pragma=foreign_keys(ON)"
	}

	db, err := sql.Open("sqlite", dsn)
	if err != nil {
		return nil, fmt.Errorf("open sqlite: %w", err)
	}
	db.SetMaxOpenConns(1)

	s := &Store{db: db, cat: cat}
	if err := s.migrate(); err != nil {
		_ = db.Close()
		return nil, err
	}
	if err := s.seedDefaults(); err != nil {
		_ = db.Close()
		return nil, err
	}
	return s, nil
}

func (s *Store) Close() error {
	return s.db.Close()
}

func (s *Store) migrate() error {
	stmts := []string{
		`CREATE TABLE IF NOT EXISTS player_profile (
			id INTEGER PRIMARY KEY CHECK (id = 1),
			nickname TEXT NOT NULL,
			level INTEGER NOT NULL,
			xp INTEGER NOT NULL,
			rank_tier TEXT NOT NULL,
			avatar_id TEXT NOT NULL,
			frame_id TEXT NOT NULL,
			bp INTEGER NOT NULL,
			tickets INTEGER NOT NULL,
			diamonds INTEGER NOT NULL,
			showcase_hero_id TEXT NOT NULL,
			showcase_skin_id TEXT NOT NULL,
			updated_at TEXT NOT NULL
		);`,
		`CREATE TABLE IF NOT EXISTS owned_heroes (
			hero_id TEXT PRIMARY KEY
		);`,
		`CREATE TABLE IF NOT EXISTS owned_skins (
			skin_id TEXT PRIMARY KEY
		);`,
		`CREATE TABLE IF NOT EXISTS preparations (
			hero_id TEXT PRIMARY KEY,
			emblem_id TEXT NOT NULL,
			talent1_id TEXT NOT NULL,
			talent2_id TEXT NOT NULL,
			talent3_id TEXT NOT NULL,
			spell_id TEXT NOT NULL,
			active_build_idx INTEGER NOT NULL,
			builds_json TEXT NOT NULL
		);`,
		`CREATE TABLE IF NOT EXISTS match_history (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			mode TEXT NOT NULL,
			difficulty TEXT NOT NULL,
			hero_id TEXT NOT NULL,
			skin_id TEXT NOT NULL,
			result TEXT NOT NULL,
			kills INTEGER NOT NULL,
			deaths INTEGER NOT NULL,
			assists INTEGER NOT NULL,
			gold INTEGER NOT NULL,
			damage_dealt INTEGER NOT NULL,
			duration_sec INTEGER NOT NULL,
			mvp INTEGER NOT NULL,
			created_at TEXT NOT NULL
		);`,
	}
	for _, stmt := range stmts {
		if _, err := s.db.Exec(stmt); err != nil {
			return fmt.Errorf("migrate sqlite: %w", err)
		}
	}
	return nil
}

func (s *Store) seedDefaults() error {
	now := time.Now().UTC().Format(time.RFC3339)

	var count int
	if err := s.db.QueryRow(`SELECT COUNT(*) FROM player_profile WHERE id = 1`).Scan(&count); err != nil {
		return err
	}
	if count == 0 {
		_, err := s.db.Exec(`
			INSERT INTO player_profile (
				id, nickname, level, xp, rank_tier, avatar_id, frame_id,
				bp, tickets, diamonds, showcase_hero_id, showcase_skin_id, updated_at
			) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
			1, "TYR", 1, 0, "Offline Legend", "avatar_crimson", "frame_gold",
			32000, 500, 1000, "kael", "kael_classic", now,
		)
		if err != nil {
			return err
		}
	}

	for _, h := range s.cat.Heroes {
		if h.OwnedDefault {
			if _, err := s.db.Exec(`INSERT OR IGNORE INTO owned_heroes (hero_id) VALUES (?)`, h.ID); err != nil {
				return err
			}
		}
		if err := s.ensurePreparationSeeded(h); err != nil {
			return err
		}
	}

	for _, sk := range s.cat.Skins {
		if sk.OwnedDefault {
			if _, err := s.db.Exec(`INSERT OR IGNORE INTO owned_skins (skin_id) VALUES (?)`, sk.ID); err != nil {
				return err
			}
		}
	}
	return nil
}

func (s *Store) ensurePreparationSeeded(h catalog.HeroDef) error {
	var exists int
	if err := s.db.QueryRow(`SELECT COUNT(*) FROM preparations WHERE hero_id = ?`, h.ID).Scan(&exists); err != nil {
		return err
	}
	if exists > 0 {
		return nil
	}

	emb := s.cat.EmblemByID[h.DefaultEmblem]
	t1, t2, t3 := firstTalent(emb.Talents.Tier1), firstTalent(emb.Talents.Tier2), firstTalent(emb.Talents.Tier3)
	presets := []BuildPreset{
		{Name: "Pro Sustain", Items: append([]string{}, h.DefaultBuild...)},
		{Name: "Burst Core", Items: append([]string{}, h.DefaultBuild...)},
		{Name: "Counter Tank", Items: append([]string{}, h.DefaultBuild...)},
	}
	raw, err := json.Marshal(presets)
	if err != nil {
		return err
	}

	_, err = s.db.Exec(`
		INSERT INTO preparations (
			hero_id, emblem_id, talent1_id, talent2_id, talent3_id, spell_id, active_build_idx, builds_json
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
		h.ID, h.DefaultEmblem, t1, t2, t3, h.DefaultSpell, 0, string(raw),
	)
	return err
}

func firstTalent(list []catalog.TalentDef) string {
	if len(list) == 0 {
		return ""
	}
	return list[0].ID
}

func (s *Store) GetBootstrap() (*BootstrapData, error) {
	prof, err := s.GetProfile()
	if err != nil {
		return nil, err
	}
	heroes, err := s.getOwnedHeroes()
	if err != nil {
		return nil, err
	}
	skins, err := s.getOwnedSkins()
	if err != nil {
		return nil, err
	}
	preps, err := s.getAllPreparations()
	if err != nil {
		return nil, err
	}
	matches, err := s.ListMatches(30)
	if err != nil {
		return nil, err
	}
	return &BootstrapData{
		Profile:      *prof,
		OwnedHeroes:  heroes,
		OwnedSkins:   skins,
		Preparations: preps,
		MatchHistory: matches,
		Catalog:      s.cat,
	}, nil
}

func (s *Store) GetProfile() (*Profile, error) {
	var p Profile
	err := s.db.QueryRow(`
		SELECT id, nickname, level, xp, rank_tier, avatar_id, frame_id,
		       bp, tickets, diamonds, showcase_hero_id, showcase_skin_id, updated_at
		FROM player_profile WHERE id = 1`,
	).Scan(
		&p.ID, &p.Nickname, &p.Level, &p.XP, &p.RankTier, &p.AvatarID, &p.FrameID,
		&p.BP, &p.Tickets, &p.Diamonds, &p.ShowcaseHeroID, &p.ShowcaseSkinID, &p.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &p, nil
}

func (s *Store) UpdateProfile(nickname, avatarID, frameID, showcaseHeroID, showcaseSkinID string) (*Profile, error) {
	cur, err := s.GetProfile()
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(nickname) != "" {
		name := strings.TrimSpace(nickname)
		if len(name) > 24 {
			name = name[:24]
		}
		cur.Nickname = name
	}
	if avatarID != "" {
		cur.AvatarID = avatarID
	}
	if frameID != "" {
		cur.FrameID = frameID
	}
	if showcaseHeroID != "" {
		if _, ok := s.cat.HeroByID[showcaseHeroID]; !ok {
			return nil, fmt.Errorf("%w: unknown showcase_hero_id %s", ErrInvalidInput, showcaseHeroID)
		}
		cur.ShowcaseHeroID = showcaseHeroID
	}
	if showcaseSkinID != "" {
		sk, ok := s.cat.SkinByID[showcaseSkinID]
		if !ok {
			return nil, fmt.Errorf("%w: unknown showcase_skin_id %s", ErrInvalidInput, showcaseSkinID)
		}
		if showcaseHeroID == "" {
			cur.ShowcaseHeroID = sk.HeroID
		}
		cur.ShowcaseSkinID = showcaseSkinID
	}
	cur.UpdatedAt = time.Now().UTC().Format(time.RFC3339)

	_, err = s.db.Exec(`
		UPDATE player_profile
		SET nickname = ?, avatar_id = ?, frame_id = ?, showcase_hero_id = ?, showcase_skin_id = ?, updated_at = ?
		WHERE id = 1`,
		cur.Nickname, cur.AvatarID, cur.FrameID, cur.ShowcaseHeroID, cur.ShowcaseSkinID, cur.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return cur, nil
}

func (s *Store) GrantCurrency(bp, tickets, diamonds int) (*Profile, error) {
	if bp < 0 || tickets < 0 || diamonds < 0 {
		return nil, fmt.Errorf("%w: currency grant must be non-negative", ErrInvalidInput)
	}
	now := time.Now().UTC().Format(time.RFC3339)
	_, err := s.db.Exec(`
		UPDATE player_profile
		SET bp = bp + ?, tickets = tickets + ?, diamonds = diamonds + ?, updated_at = ?
		WHERE id = 1`,
		bp, tickets, diamonds, now,
	)
	if err != nil {
		return nil, err
	}
	return s.GetProfile()
}

func (s *Store) Buy(kind, id, currency string) (*Profile, []string, []string, error) {
	if currency != "bp" && currency != "diamonds" {
		return nil, nil, nil, fmt.Errorf("%w: currency must be bp or diamonds", ErrInvalidInput)
	}

	tx, err := s.db.Begin()
	if err != nil {
		return nil, nil, nil, err
	}
	defer func() { _ = tx.Rollback() }()

	var bp, diamonds int
	if err := tx.QueryRow(`SELECT bp, diamonds FROM player_profile WHERE id = 1`).Scan(&bp, &diamonds); err != nil {
		return nil, nil, nil, err
	}

	var price int
	switch kind {
	case "hero":
		h, ok := s.cat.HeroByID[id]
		if !ok {
			return nil, nil, nil, fmt.Errorf("%w: hero %s", ErrNotFound, id)
		}
		var owned int
		if err := tx.QueryRow(`SELECT COUNT(*) FROM owned_heroes WHERE hero_id = ?`, id).Scan(&owned); err != nil {
			return nil, nil, nil, err
		}
		if owned > 0 {
			return nil, nil, nil, fmt.Errorf("%w: hero %s", ErrAlreadyOwned, id)
		}
		if currency == "bp" {
			price = h.PriceBP
		} else {
			price = h.PriceDiamonds
		}
		if err := deductCurrency(tx, currency, price, bp, diamonds); err != nil {
			return nil, nil, nil, err
		}
		if _, err := tx.Exec(`INSERT INTO owned_heroes (hero_id) VALUES (?)`, id); err != nil {
			return nil, nil, nil, err
		}
		// Auto-unlock the hero's classic skin as part of hero ownership.
		classicSkinID := id + "_classic"
		if _, ok := s.cat.SkinByID[classicSkinID]; ok {
			if _, err := tx.Exec(`INSERT OR IGNORE INTO owned_skins (skin_id) VALUES (?)`, classicSkinID); err != nil {
				return nil, nil, nil, err
			}
		}
	case "skin":
		sk, ok := s.cat.SkinByID[id]
		if !ok {
			return nil, nil, nil, fmt.Errorf("%w: skin %s", ErrNotFound, id)
		}
		var owned int
		if err := tx.QueryRow(`SELECT COUNT(*) FROM owned_skins WHERE skin_id = ?`, id).Scan(&owned); err != nil {
			return nil, nil, nil, err
		}
		if owned > 0 {
			return nil, nil, nil, fmt.Errorf("%w: skin %s", ErrAlreadyOwned, id)
		}
		if currency == "bp" {
			price = sk.PriceBP
		} else {
			price = sk.PriceDiamonds
		}
		if err := deductCurrency(tx, currency, price, bp, diamonds); err != nil {
			return nil, nil, nil, err
		}
		if _, err := tx.Exec(`INSERT INTO owned_skins (skin_id) VALUES (?)`, id); err != nil {
			return nil, nil, nil, err
		}
	default:
		return nil, nil, nil, fmt.Errorf("%w: kind must be hero or skin", ErrInvalidInput)
	}

	if err := tx.Commit(); err != nil {
		return nil, nil, nil, err
	}

	prof, err := s.GetProfile()
	if err != nil {
		return nil, nil, nil, err
	}
	heroes, err := s.getOwnedHeroes()
	if err != nil {
		return nil, nil, nil, err
	}
	skins, err := s.getOwnedSkins()
	if err != nil {
		return nil, nil, nil, err
	}
	return prof, heroes, skins, nil
}

func deductCurrency(tx *sql.Tx, currency string, price, bp, diamonds int) error {
	now := time.Now().UTC().Format(time.RFC3339)
	if currency == "bp" {
		if bp < price {
			return fmt.Errorf("%w: need %d BP, have %d", ErrInsufficientFunds, price, bp)
		}
		_, err := tx.Exec(`UPDATE player_profile SET bp = bp - ?, updated_at = ? WHERE id = 1`, price, now)
		return err
	}
	if diamonds < price {
		return fmt.Errorf("%w: need %d Diamonds, have %d", ErrInsufficientFunds, price, diamonds)
	}
	_, err := tx.Exec(`UPDATE player_profile SET diamonds = diamonds - ?, updated_at = ? WHERE id = 1`, price, now)
	return err
}

func (s *Store) GetPreparation(heroID string) (*Preparation, error) {
	if _, ok := s.cat.HeroByID[heroID]; !ok {
		return nil, fmt.Errorf("%w: hero %s", ErrNotFound, heroID)
	}
	var p Preparation
	var buildsJSON string
	err := s.db.QueryRow(`
		SELECT hero_id, emblem_id, talent1_id, talent2_id, talent3_id, spell_id, active_build_idx, builds_json
		FROM preparations WHERE hero_id = ?`, heroID,
	).Scan(&p.HeroID, &p.EmblemID, &p.Talent1ID, &p.Talent2ID, &p.Talent3ID, &p.SpellID, &p.ActiveBuildIdx, &buildsJSON)
	if err != nil {
		return nil, err
	}
	if err := json.Unmarshal([]byte(buildsJSON), &p.Builds); err != nil {
		return nil, err
	}
	return &p, nil
}

func (s *Store) UpdatePreparation(heroID string, p Preparation) (*Preparation, error) {
	if _, ok := s.cat.HeroByID[heroID]; !ok {
		return nil, fmt.Errorf("%w: hero %s", ErrNotFound, heroID)
	}
	if _, ok := s.cat.EmblemByID[p.EmblemID]; !ok {
		return nil, fmt.Errorf("%w: unknown emblem_id %s", ErrInvalidInput, p.EmblemID)
	}
	if _, ok := s.cat.SpellByID[p.SpellID]; !ok {
		return nil, fmt.Errorf("%w: unknown spell_id %s", ErrInvalidInput, p.SpellID)
	}
	if len(p.Builds) == 0 || len(p.Builds) > 3 {
		return nil, fmt.Errorf("%w: builds must contain 1..3 presets", ErrInvalidInput)
	}
	if p.ActiveBuildIdx < 0 || p.ActiveBuildIdx >= len(p.Builds) {
		return nil, fmt.Errorf("%w: active_build_idx out of range", ErrInvalidInput)
	}
	for _, b := range p.Builds {
		if len(b.Items) != 6 {
			return nil, fmt.Errorf("%w: each build preset must have exactly 6 item slots", ErrInvalidInput)
		}
		for _, itemID := range b.Items {
			if _, ok := s.cat.ItemByID[itemID]; !ok {
				return nil, fmt.Errorf("%w: unknown item_id %s", ErrInvalidInput, itemID)
			}
		}
	}

	p.HeroID = heroID
	raw, err := json.Marshal(p.Builds)
	if err != nil {
		return nil, err
	}
	_, err = s.db.Exec(`
		UPDATE preparations
		SET emblem_id = ?, talent1_id = ?, talent2_id = ?, talent3_id = ?, spell_id = ?, active_build_idx = ?, builds_json = ?
		WHERE hero_id = ?`,
		p.EmblemID, p.Talent1ID, p.Talent2ID, p.Talent3ID, p.SpellID, p.ActiveBuildIdx, string(raw), heroID,
	)
	if err != nil {
		return nil, err
	}
	return &p, nil
}

func (s *Store) RecordMatch(req MatchRecord) (*MatchRecord, *MatchReward, *Profile, error) {
	if _, ok := s.cat.HeroByID[req.HeroID]; !ok {
		return nil, nil, nil, fmt.Errorf("%w: unknown hero_id %s", ErrInvalidInput, req.HeroID)
	}
	res := strings.ToUpper(strings.TrimSpace(req.Result))
	if res != "WIN" && res != "LOSS" {
		return nil, nil, nil, fmt.Errorf("%w: result must be WIN or LOSS", ErrInvalidInput)
	}
	if req.Mode == "" {
		req.Mode = "VS_AI_5V5"
	}
	if req.Difficulty == "" {
		req.Difficulty = "Normal"
	}
	if req.SkinID == "" {
		req.SkinID = req.HeroID + "_classic"
	}
	now := time.Now().UTC().Format(time.RFC3339)

	mvpInt := 0
	if req.MVP {
		mvpInt = 1
	}

	tx, err := s.db.Begin()
	if err != nil {
		return nil, nil, nil, err
	}
	defer func() { _ = tx.Rollback() }()

	insertRes, err := tx.Exec(`
		INSERT INTO match_history (
			mode, difficulty, hero_id, skin_id, result, kills, deaths, assists,
			gold, damage_dealt, duration_sec, mvp, created_at
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		req.Mode, req.Difficulty, req.HeroID, req.SkinID, res,
		req.Kills, req.Deaths, req.Assists, req.Gold, req.DamageDealt, req.DurationSec, mvpInt, now,
	)
	if err != nil {
		return nil, nil, nil, err
	}
	id, _ := insertRes.LastInsertId()
	req.ID = id
	req.Result = res
	req.CreatedAt = now

	bpGained := 180 + req.Kills*15 + req.Assists*8
	xpGained := 120 + req.DurationSec/6
	ticketsGained := 15
	if res == "WIN" {
		bpGained += 220
		xpGained += 140
		ticketsGained += 25
	}
	if req.MVP {
		bpGained += 80
		xpGained += 60
	}

	var curLevel, curXP int
	if err := tx.QueryRow(`SELECT level, xp FROM player_profile WHERE id = 1`).Scan(&curLevel, &curXP); err != nil {
		return nil, nil, nil, err
	}
	newXP := curXP + xpGained
	newLevel := curLevel
	leveledUp := false
	for newXP >= xpNeededForLevel(newLevel) {
		newXP -= xpNeededForLevel(newLevel)
		newLevel++
		leveledUp = true
	}

	if _, err := tx.Exec(`
		UPDATE player_profile
		SET level = ?, xp = ?, bp = bp + ?, tickets = tickets + ?, updated_at = ?
		WHERE id = 1`,
		newLevel, newXP, bpGained, ticketsGained, now,
	); err != nil {
		return nil, nil, nil, err
	}

	if err := tx.Commit(); err != nil {
		return nil, nil, nil, err
	}

	prof, err := s.GetProfile()
	if err != nil {
		return nil, nil, nil, err
	}
	reward := &MatchReward{
		BPGained:      bpGained,
		XPGained:      xpGained,
		TicketsGained: ticketsGained,
		LeveledUp:     leveledUp,
	}
	return &req, reward, prof, nil
}

func xpNeededForLevel(level int) int {
	return 300 + (level-1)*120
}

func (s *Store) ListMatches(limit int) ([]MatchRecord, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	rows, err := s.db.Query(`
		SELECT id, mode, difficulty, hero_id, skin_id, result, kills, deaths, assists,
		       gold, damage_dealt, duration_sec, mvp, created_at
		FROM match_history
		ORDER BY id DESC
		LIMIT ?`, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]MatchRecord, 0)
	for rows.Next() {
		var m MatchRecord
		var mvpInt int
		if err := rows.Scan(
			&m.ID, &m.Mode, &m.Difficulty, &m.HeroID, &m.SkinID, &m.Result,
			&m.Kills, &m.Deaths, &m.Assists, &m.Gold, &m.DamageDealt, &m.DurationSec,
			&mvpInt, &m.CreatedAt,
		); err != nil {
			return nil, err
		}
		m.MVP = mvpInt != 0
		out = append(out, m)
	}
	return out, rows.Err()
}

func (s *Store) getOwnedHeroes() ([]string, error) {
	rows, err := s.db.Query(`SELECT hero_id FROM owned_heroes ORDER BY hero_id ASC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]string, 0)
	for rows.Next() {
		var id string
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		out = append(out, id)
	}
	return out, rows.Err()
}

func (s *Store) getOwnedSkins() ([]string, error) {
	rows, err := s.db.Query(`SELECT skin_id FROM owned_skins ORDER BY skin_id ASC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]string, 0)
	for rows.Next() {
		var id string
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		out = append(out, id)
	}
	return out, rows.Err()
}

func (s *Store) getAllPreparations() (map[string]Preparation, error) {
	rows, err := s.db.Query(`
		SELECT hero_id, emblem_id, talent1_id, talent2_id, talent3_id, spell_id, active_build_idx, builds_json
		FROM preparations`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make(map[string]Preparation)
	for rows.Next() {
		var p Preparation
		var buildsJSON string
		if err := rows.Scan(&p.HeroID, &p.EmblemID, &p.Talent1ID, &p.Talent2ID, &p.Talent3ID, &p.SpellID, &p.ActiveBuildIdx, &buildsJSON); err != nil {
			return nil, err
		}
		if err := json.Unmarshal([]byte(buildsJSON), &p.Builds); err != nil {
			return nil, err
		}
		out[p.HeroID] = p
	}
	return out, rows.Err()
}
