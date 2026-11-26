package api_test

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"testing"

	"moba-offline/server/internal/api"
	"moba-offline/server/internal/catalog"
	"moba-offline/server/internal/store"
)

func newTestEnv(t *testing.T) http.Handler {
	t.Helper()
	catalogDir := filepath.Join("..", "..", "..", "shared", "data")
	cat, err := catalog.Load(catalogDir)
	if err != nil {
		t.Fatalf("catalog.Load failed: %v", err)
	}
	dbPath := filepath.Join(t.TempDir(), "test.db")
	st, err := store.Open(dbPath, cat)
	if err != nil {
		t.Fatalf("store.Open failed: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })
	return api.NewHandler(st).Routes()
}

func doReq(t *testing.T, h http.Handler, method, path string, body any) *httptest.ResponseRecorder {
	t.Helper()
	var buf bytes.Buffer
	if body != nil {
		if err := json.NewEncoder(&buf).Encode(body); err != nil {
			t.Fatalf("encode body: %v", err)
		}
	}
	req := httptest.NewRequest(method, path, &buf)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestHealthAndBootstrap(t *testing.T) {
	h := newTestEnv(t)

	rec := doReq(t, h, http.MethodGet, "/health", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /health status=%d body=%s", rec.Code, rec.Body.String())
	}

	rec = doReq(t, h, http.MethodGet, "/api/v1/bootstrap", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /api/v1/bootstrap status=%d body=%s", rec.Code, rec.Body.String())
	}

	var boot store.BootstrapData
	if err := json.Unmarshal(rec.Body.Bytes(), &boot); err != nil {
		t.Fatalf("unmarshal bootstrap: %v", err)
	}
	if boot.Profile.Nickname != "TYR" || boot.Profile.BP != 32000 || boot.Profile.Diamonds != 1000 {
		t.Fatalf("unexpected seeded profile: %+v", boot.Profile)
	}
	if len(boot.Catalog.Heroes) != 5 || len(boot.Catalog.Skins) != 15 || len(boot.Catalog.Items) != 18 {
		t.Fatalf("unexpected catalog counts: heroes=%d skins=%d items=%d",
			len(boot.Catalog.Heroes), len(boot.Catalog.Skins), len(boot.Catalog.Items))
	}
	if len(boot.OwnedHeroes) != 3 {
		t.Fatalf("expected 3 default owned heroes, got %v", boot.OwnedHeroes)
	}
}

func TestProfileUpdateAndShowcase(t *testing.T) {
	h := newTestEnv(t)

	rec := doReq(t, h, http.MethodPut, "/api/v1/profile", map[string]string{
		"nickname":         "CommanderTYR",
		"showcase_hero_id": "aegis",
		"showcase_skin_id": "aegis_classic",
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("PUT /api/v1/profile status=%d body=%s", rec.Code, rec.Body.String())
	}

	var resp struct {
		Profile store.Profile `json:"profile"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal profile: %v", err)
	}
	if resp.Profile.Nickname != "CommanderTYR" || resp.Profile.ShowcaseHeroID != "aegis" {
		t.Fatalf("profile not updated: %+v", resp.Profile)
	}
}

func TestShopBuyFlows(t *testing.T) {
	h := newTestEnv(t)

	// Valid purchase: Lyra costs 24000 BP, initial BP is 32000.
	rec := doReq(t, h, http.MethodPost, "/api/v1/shop/buy", map[string]string{
		"kind":     "hero",
		"id":       "lyra",
		"currency": "bp",
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("buy lyra status=%d body=%s", rec.Code, rec.Body.String())
	}
	var buyResp struct {
		Profile     store.Profile `json:"profile"`
		OwnedHeroes []string      `json:"owned_heroes"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &buyResp); err != nil {
		t.Fatalf("unmarshal buyResp: %v", err)
	}
	if buyResp.Profile.BP != 8000 {
		t.Fatalf("expected 8000 BP left, got %d", buyResp.Profile.BP)
	}

	// Duplicate purchase must fail with 409 Conflict.
	rec = doReq(t, h, http.MethodPost, "/api/v1/shop/buy", map[string]string{
		"kind":     "hero",
		"id":       "lyra",
		"currency": "bp",
	})
	if rec.Code != http.StatusConflict {
		t.Fatalf("expected 409 Conflict on duplicate buy, got %d body=%s", rec.Code, rec.Body.String())
	}

	// Insufficient funds: Nyx costs 32000 BP, only 8000 BP left -> 400 Bad Request.
	rec = doReq(t, h, http.MethodPost, "/api/v1/shop/buy", map[string]string{
		"kind":     "hero",
		"id":       "nyx",
		"currency": "bp",
	})
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 on insufficient BP, got %d body=%s", rec.Code, rec.Body.String())
	}
}

func TestPreparationPersistence(t *testing.T) {
	h := newTestEnv(t)

	payload := store.Preparation{
		HeroID:         "kael",
		EmblemID:       "assassin",
		Talent1ID:      "rupture",
		Talent2ID:      "master_assassin",
		Talent3ID:      "killing_spree",
		SpellID:        "flicker",
		ActiveBuildIdx: 1,
		Builds: []store.BuildPreset{
			{Name: "Sustain", Items: []string{"warrior_boots", "blood_cleaver", "berserker_edge", "aegis_plate", "sky_breaker", "immortal_core"}},
			{Name: "Full Burst", Items: []string{"swift_boots", "sky_breaker", "berserker_edge", "blood_cleaver", "wind_scarlet", "immortal_core"}},
			{Name: "Tanky", Items: []string{"tough_greaves", "aegis_plate", "radiant_mantle", "blood_cleaver", "guardian_crest", "immortal_core"}},
		},
	}

	rec := doReq(t, h, http.MethodPut, "/api/v1/preparation/kael", payload)
	if rec.Code != http.StatusOK {
		t.Fatalf("PUT preparation status=%d body=%s", rec.Code, rec.Body.String())
	}

	rec = doReq(t, h, http.MethodGet, "/api/v1/preparation/kael", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET preparation status=%d body=%s", rec.Code, rec.Body.String())
	}

	var resp struct {
		Preparation store.Preparation `json:"preparation"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal prep: %v", err)
	}
	if resp.Preparation.EmblemID != "assassin" || resp.Preparation.SpellID != "flicker" || resp.Preparation.ActiveBuildIdx != 1 {
		t.Fatalf("preparation mismatch: %+v", resp.Preparation)
	}
	if resp.Preparation.Builds[1].Items[1] != "sky_breaker" {
		t.Fatalf("unexpected build preset item: %+v", resp.Preparation.Builds[1])
	}
}

func TestMatchSubmissionAndHistory(t *testing.T) {
	h := newTestEnv(t)

	rec := doReq(t, h, http.MethodPost, "/api/v1/matches", store.MatchRecord{
		Mode:        "VS_AI_5V5",
		Difficulty:  "Normal",
		HeroID:      "kael",
		SkinID:      "kael_classic",
		Result:      "WIN",
		Kills:       12,
		Deaths:      2,
		Assists:     8,
		Gold:        11400,
		DamageDealt: 58200,
		DurationSec: 540,
		MVP:         true,
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("POST /api/v1/matches status=%d body=%s", rec.Code, rec.Body.String())
	}

	var postResp struct {
		Match   store.MatchRecord `json:"match"`
		Reward  store.MatchReward `json:"reward"`
		Profile store.Profile     `json:"profile"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &postResp); err != nil {
		t.Fatalf("unmarshal match resp: %v", err)
	}
	if postResp.Reward.BPGained <= 0 || !postResp.Reward.LeveledUp || postResp.Profile.Level < 2 {
		t.Fatalf("unexpected reward/levelup: reward=%+v prof=%+v", postResp.Reward, postResp.Profile)
	}

	rec = doReq(t, h, http.MethodGet, "/api/v1/matches", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /api/v1/matches status=%d body=%s", rec.Code, rec.Body.String())
	}
	var listResp struct {
		Matches []store.MatchRecord `json:"matches"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &listResp); err != nil {
		t.Fatalf("unmarshal matches: %v", err)
	}
	if len(listResp.Matches) != 1 || listResp.Matches[0].Kills != 12 {
		t.Fatalf("expected 1 recorded match, got %+v", listResp.Matches)
	}
}
