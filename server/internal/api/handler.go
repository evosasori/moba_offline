package api

import (
	"encoding/json"
	"errors"
	"net/http"

	"moba-offline/server/internal/store"
)

type Handler struct {
	store *store.Store
}

func NewHandler(st *store.Store) *Handler {
	return &Handler{store: st}
}

func (h *Handler) Routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", h.handleHealth)
	mux.HandleFunc("GET /api/v1/bootstrap", h.handleBootstrap)
	mux.HandleFunc("PUT /api/v1/profile", h.handleUpdateProfile)
	mux.HandleFunc("POST /api/v1/profile/grant-currency", h.handleGrantCurrency)
	mux.HandleFunc("POST /api/v1/shop/buy", h.handleShopBuy)
	mux.HandleFunc("GET /api/v1/preparation/{hero_id}", h.handleGetPreparation)
	mux.HandleFunc("PUT /api/v1/preparation/{hero_id}", h.handleUpdatePreparation)
	mux.HandleFunc("GET /api/v1/matches", h.handleListMatches)
	mux.HandleFunc("POST /api/v1/matches", h.handleRecordMatch)
	return withCORS(mux)
}

func withCORS(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, OPTIONS")
		w.Header().Set("Access-Control-Allow-Headers", "Content-Type")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func (h *Handler) handleHealth(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{
		"status": "ok",
		"mode":   "local-offline",
	})
}

func (h *Handler) handleBootstrap(w http.ResponseWriter, _ *http.Request) {
	data, err := h.store.GetBootstrap()
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, data)
}

func (h *Handler) handleUpdateProfile(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Nickname       string `json:"nickname"`
		AvatarID       string `json:"avatar_id"`
		FrameID        string `json:"frame_id"`
		ShowcaseHeroID string `json:"showcase_hero_id"`
		ShowcaseSkinID string `json:"showcase_skin_id"`
	}
	if err := decodeJSON(r, &req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	prof, err := h.store.UpdateProfile(req.Nickname, req.AvatarID, req.FrameID, req.ShowcaseHeroID, req.ShowcaseSkinID)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"profile": prof})
}

func (h *Handler) handleGrantCurrency(w http.ResponseWriter, r *http.Request) {
	var req struct {
		BP       int `json:"bp"`
		Tickets  int `json:"tickets"`
		Diamonds int `json:"diamonds"`
	}
	if err := decodeJSON(r, &req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	prof, err := h.store.GrantCurrency(req.BP, req.Tickets, req.Diamonds)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"profile": prof})
}

func (h *Handler) handleShopBuy(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Kind     string `json:"kind"`
		ID       string `json:"id"`
		Currency string `json:"currency"`
	}
	if err := decodeJSON(r, &req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	prof, heroes, skins, err := h.store.Buy(req.Kind, req.ID, req.Currency)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"profile":      prof,
		"owned_heroes": heroes,
		"owned_skins":  skins,
	})
}

func (h *Handler) handleGetPreparation(w http.ResponseWriter, r *http.Request) {
	heroID := r.PathValue("hero_id")
	prep, err := h.store.GetPreparation(heroID)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"preparation": prep})
}

func (h *Handler) handleUpdatePreparation(w http.ResponseWriter, r *http.Request) {
	heroID := r.PathValue("hero_id")
	var req store.Preparation
	if err := decodeJSON(r, &req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	prep, err := h.store.UpdatePreparation(heroID, req)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"preparation": prep})
}

func (h *Handler) handleListMatches(w http.ResponseWriter, _ *http.Request) {
	matches, err := h.store.ListMatches(30)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"matches": matches})
}

func (h *Handler) handleRecordMatch(w http.ResponseWriter, r *http.Request) {
	var req store.MatchRecord
	if err := decodeJSON(r, &req); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}
	match, reward, prof, err := h.store.RecordMatch(req)
	if err != nil {
		writeErr(w, err)
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"match":   match,
		"reward":  reward,
		"profile": prof,
	})
}

func decodeJSON(r *http.Request, dst any) error {
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	return dec.Decode(dst)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, err error) {
	status := http.StatusInternalServerError
	switch {
	case errors.Is(err, store.ErrNotFound):
		status = http.StatusNotFound
	case errors.Is(err, store.ErrAlreadyOwned):
		status = http.StatusConflict
	case errors.Is(err, store.ErrInsufficientFunds), errors.Is(err, store.ErrInvalidInput):
		status = http.StatusBadRequest
	}
	writeJSON(w, status, map[string]string{"error": err.Error()})
}
