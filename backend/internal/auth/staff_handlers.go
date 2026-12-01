package auth

import (
	"context"
	"net/http"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

type staffLoginRequest struct {
	Email    string `json:"email" validate:"required,email,max=254"`
	Password string `json:"password" validate:"required,max=128"`
}

func (h *handlers) staffLogin(w http.ResponseWriter, r *http.Request) error {
	var in staffLoginRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := h.svc.StaffLogin(r.Context(), in.Email, in.Password)
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

type challengeRequest struct {
	Challenge string `json:"challenge" validate:"required,max=64"`
}

func (h *handlers) staffMFASetup(w http.ResponseWriter, r *http.Request) error {
	var in challengeRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := h.svc.StaffMFASetup(r.Context(), in.Challenge)
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

type mfaVerifyRequest struct {
	Challenge string `json:"challenge" validate:"required,max=64"`
	Code      string `json:"code" validate:"required,numeric,len=6"`
}

func (h *handlers) staffMFAVerify(w http.ResponseWriter, r *http.Request) error {
	var in mfaVerifyRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := h.svc.StaffMFAVerify(r.Context(), in.Challenge, in.Code, meta(r, "admin-console"))
	if err != nil {
		return err
	}
	response.OK(w, out, "Signed in.")
	return nil
}

type changePasswordRequest struct {
	CurrentPassword string `json:"current_password" validate:"required,max=128"`
	NewPassword     string `json:"new_password" validate:"required,max=128"`
}

func (h *handlers) staffChangePassword(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in changePasswordRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if err := h.svc.StaffChangePassword(r.Context(), p, in.CurrentPassword, in.NewPassword); err != nil {
		return err
	}
	response.OK(w, nil, "Password changed. Please sign in again.")
	return nil
}

func (h *handlers) listStaff(w http.ResponseWriter, r *http.Request) error {
	q, err := listing.Parse(r, staffSorts, "name")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "ACTIVE", "INVITED", "DEACTIVATED")
	if err != nil {
		return err
	}
	page, err := h.svc.ListStaff(r.Context(), q, status)
	if err != nil {
		return err
	}
	response.OK(w, page, "")
	return nil
}

func (h *handlers) staffRoles(w http.ResponseWriter, r *http.Request) error {
	roles, err := h.svc.StaffRoles(r.Context())
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"roles": roles}, "")
	return nil
}

type createStaffRequest struct {
	Email    string   `json:"email" validate:"required,email,max=254"`
	FullName string   `json:"full_name" validate:"required,min=2,max=120"`
	Roles    []string `json:"roles" validate:"required,min=1,max=3,dive,required"`
}

func (h *handlers) createStaff(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in createStaffRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := h.svc.CreateStaff(r.Context(), p, in.Email, in.FullName, in.Roles)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.Created(w, out, "Staff account created. Share the temporary password privately; it is shown only once.")
	return nil
}

type rolesRequest struct {
	Roles []string `json:"roles" validate:"required,min=1,max=3,dive,required"`
}

type staffReasonRequest struct {
	Reason string `json:"reason" validate:"required,min=5,max=1000"`
}

func (h *handlers) setStaffRoles(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "staffID")
	if err != nil {
		return err
	}
	var in rolesRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := h.svc.SetStaffRoles(r.Context(), p, id, in.Roles)
	if err != nil {
		return err
	}
	response.OK(w, out, "Roles updated.")
	return nil
}

// staffAction runs a change to a staff account that needs a reason.
func (h *handlers) staffAction(w http.ResponseWriter, r *http.Request,
	fn func(context.Context, *authz.Principal, uuid.UUID, string) (*StaffMember, error)) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "staffID")
	if err != nil {
		return err
	}
	var in staffReasonRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out, err := fn(r.Context(), p, id, in.Reason)
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

func (h *handlers) deactivateStaff(w http.ResponseWriter, r *http.Request) error {
	return h.staffAction(w, r, h.svc.DeactivateStaff)
}

func (h *handlers) reactivateStaff(w http.ResponseWriter, r *http.Request) error {
	return h.staffAction(w, r, h.svc.ReactivateStaff)
}

func (h *handlers) resetStaffMFA(w http.ResponseWriter, r *http.Request) error {
	return h.staffAction(w, r, h.svc.ResetStaffMFA)
}
