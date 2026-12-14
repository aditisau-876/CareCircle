from datetime import datetime, timedelta, timezone
import hashlib
import secrets

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from .. import models, schemas
from ..database import get_db
from .auth import get_current_user


router = APIRouter(prefix="/api/tracking", tags=["Care Tracking"])


def require_family(current_user: models.User):
    if current_user.role != "family":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only family accounts can access this tracking view.",
        )


def get_owned_request(db: Session, request_id: int, family_user_id: int):
    care_request = (
        db.query(models.CareRequest)
        .filter(
            models.CareRequest.id == request_id,
            models.CareRequest.family_user_id == family_user_id,
        )
        .first()
    )
    if not care_request:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Care request not found.",
        )
    return care_request


@router.get("/{request_id}", response_model=schemas.CareTrackingRead)
def get_care_tracking(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    require_family(current_user)
    care_request = get_owned_request(db, request_id, current_user.id)

    helper_details = None
    if care_request.helper_id is not None:
        helper_profile = db.query(models.HelperProfile).filter(
            models.HelperProfile.id == care_request.helper_id
        ).first()
        if helper_profile:
            helper_user = db.query(models.User).filter(
                models.User.id == helper_profile.user_id,
                models.User.is_active.is_(True),
            ).first()
            if helper_user:
                helper_details = schemas.TrackingHelperRead(
                    full_name=helper_user.full_name
                )

    history = (
        db.query(models.CareStatusEvent)
        .filter(models.CareStatusEvent.care_request_id == care_request.id)
        .order_by(models.CareStatusEvent.created_at.asc())
        .all()
    )
    return schemas.CareTrackingRead(
        request=care_request,
        helper=helper_details,
        history=history,
    )


@router.post("/{request_id}/arrival-code", response_model=schemas.ArrivalCodeRead)
def issue_arrival_code(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Family-only: generate a short-lived code to share with the helper in person."""
    require_family(current_user)
    care_request = get_owned_request(db, request_id, current_user.id)
    if care_request.status != "arrival_requested":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="The helper has not requested arrival verification yet.",
        )

    now = datetime.now(timezone.utc)
    code = f"{secrets.randbelow(1_000_000):06d}"
    care_request.arrival_code_hash = hashlib.sha256(code.encode("utf-8")).hexdigest()
    care_request.arrival_code_expires_at = now + timedelta(minutes=10)
    care_request.arrival_code_attempts = 0
    db.add(models.CareStatusEvent(
        care_request_id=care_request.id,
        status="arrival_code_issued",
        note="A family-only arrival PIN was generated. It expires in 10 minutes.",
    ))
    db.commit()
    return schemas.ArrivalCodeRead(
        request_id=care_request.id,
        code=code,
        expires_at=care_request.arrival_code_expires_at,
        message="Share this one-time PIN with the helper in person. It expires in 10 minutes.",
    )


@router.post("/{request_id}/confirm-completion", response_model=schemas.LifecycleActionRead)
def confirm_completion(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    require_family(current_user)
    care_request = get_owned_request(db, request_id, current_user.id)
    if care_request.status != "completed":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="The helper has not marked this request completed.",
        )
    if care_request.family_confirmed_at is not None:
        return schemas.LifecycleActionRead(
            request_id=request_id,
            status=care_request.status,
            message="Completion was already confirmed.",
        )
    care_request.family_confirmed_at = datetime.now(timezone.utc)
    db.add(models.CareStatusEvent(
        care_request_id=care_request.id,
        status="family_confirmed",
        note="Family confirmed completion of the care request.",
    ))
    db.commit()
    return schemas.LifecycleActionRead(
        request_id=request_id,
        status=care_request.status,
        message="Care completion confirmed by family.",
    )


@router.get("/{request_id}/history", response_model=list[schemas.CareStatusEventRead])
def get_care_request_history(
    request_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    require_family(current_user)
    care_request = get_owned_request(db, request_id, current_user.id)
    return (
        db.query(models.CareStatusEvent)
        .filter(models.CareStatusEvent.care_request_id == care_request.id)
        .order_by(models.CareStatusEvent.created_at.asc())
        .all()
    )


@router.get("/notifications/recent", response_model=list[schemas.CareNotificationRead])
def get_recent_notifications(
    limit: int = 30,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    if current_user.role == "family":
        query = (
            db.query(models.CareStatusEvent, models.CareRequest)
            .join(models.CareRequest, models.CareRequest.id == models.CareStatusEvent.care_request_id)
            .filter(models.CareRequest.family_user_id == current_user.id)
        )
    elif current_user.role == "helper":
        helper = db.query(models.HelperProfile).filter(
            models.HelperProfile.user_id == current_user.id
        ).first()
        if not helper:
            return []
        query = (
            db.query(models.CareStatusEvent, models.CareRequest)
            .join(models.CareRequest, models.CareRequest.id == models.CareStatusEvent.care_request_id)
            .filter(models.CareRequest.helper_id == helper.id)
        )
    else:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Notifications are not available for this account role.",
        )

    records = query.order_by(
        models.CareStatusEvent.created_at.desc()
    ).limit(max(1, min(limit, 100))).all()

    return [
        schemas.CareNotificationRead(
            request_id=care_request.id,
            elderly_name=care_request.elderly_name,
            service=care_request.service,
            status=event.status,
            message=event.note or f"Request status updated to {event.status}.",
            created_at=event.created_at,
        )
        for event, care_request in records
    ]
