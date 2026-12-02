import { useEffect, useRef } from 'react';

export function useModalDialog(open = true) {
  const ref = useRef(null);

  useEffect(() => {
    const dialog = ref.current;
    if (!dialog) return undefined;
    let frame = 0;
    if (open && !dialog.open) {
      dialog.showModal();
      frame = requestAnimationFrame(() => dialog.querySelector('[data-autofocus]')?.focus());
    } else if (!open && dialog.open) {
      dialog.close();
    }
    if (!open || 'closedBy' in HTMLDialogElement.prototype) {
      return () => cancelAnimationFrame(frame);
    }

    let pressedOutside = false;
    const outside = (event) => {
      const rect = dialog.getBoundingClientRect();
      return event.clientX < rect.left
        || event.clientX > rect.right
        || event.clientY < rect.top
        || event.clientY > rect.bottom;
    };
    const onPointerDown = (event) => {
      pressedOutside = outside(event);
    };
    const onPointerUp = (event) => {
      if (pressedOutside && outside(event)) dialog.close();
      pressedOutside = false;
    };
    dialog.addEventListener('pointerdown', onPointerDown);
    dialog.addEventListener('pointerup', onPointerUp);
    return () => {
      cancelAnimationFrame(frame);
      dialog.removeEventListener('pointerdown', onPointerDown);
      dialog.removeEventListener('pointerup', onPointerUp);
    };
  }, [open]);

  return ref;
}
