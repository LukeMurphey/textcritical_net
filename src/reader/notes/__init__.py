from django.db.models import Q
from reader.models import Work, Note, NoteReference, RelatedWork
from reader.utils.work_helpers import get_division_and_verse, get_division

def get_related_references_filter(user, work_slug, division_descriptor, include_notes_for_related_works=True):
  """
  Build a Q object for NoteReference that matches the references for the given work and division.

  All conditions are combined into a single filter so that they apply to the same reference. Chaining
  filter() calls across the notereference relation would create a separate join per call, which
  duplicates notes and lets the work, division and verse conditions match different references.
  """

  references_filter = Q(note__user=user)
  related_works = None
  work = None

  if (work_slug):
      work = Work.objects.get(title_slug=work_slug)

      works_filter = Q(work_title_slug=work_slug)

      if include_notes_for_related_works:
          related_works = RelatedWork.objects.filter(work=work)

          for related_work in related_works:
              works_filter = works_filter | Q(work_title_slug=related_work.related_work.title_slug)

      references_filter &= works_filter

  if (division_descriptor and work):
      # Get the division requested
      division, verse_indicator = get_division_and_verse(work, *division_descriptor.split("/"))

      division_filter = Q(division_full_descriptor=division.get_full_division_indicator_string()) | Q(division_id=division.id)

      # Get the divisions for the related works
      if related_works:

          for related_work in related_works:
              related_division = get_division(related_work.related_work, *division.get_division_indicators())

              # Related division found, add the filter
              if related_division:
                  division_filter = division_filter | Q(division_full_descriptor=related_division.get_full_division_indicator_string()) | Q(division_id=related_division.id)

      references_filter &= division_filter

      # Filter down to the verse if necessary
      if (verse_indicator):
          references_filter &= Q(verse_indicator=verse_indicator)

  return references_filter

def get_related_references(user, work_slug, division_descriptor, include_notes_for_related_works=True):
  """
  Get the note references (for the given user) that match the given work and division.
  """
  references_filter = get_related_references_filter(user, work_slug, division_descriptor, include_notes_for_related_works)
  return NoteReference.objects.filter(references_filter)

def get_related_notes(user, work_slug, division_descriptor, search=None, page=None, count=10, include_notes_for_related_works = True):

  # Get the notes for the logged in user
  notes = Note.objects.filter(user=user)

  # Filter down to the notes with a matching reference (each note is returned once, even if several references match)
  if (work_slug):
      references = get_related_references(user, work_slug, division_descriptor, include_notes_for_related_works)
      notes = notes.filter(id__in=references.values('note_id'))

  if (search):
      notes = notes.filter((Q(title__icontains=search) | Q(text__icontains=search)))

  # Paginate the data
  if (page):
      start = page * count
      end = start + count

      # Cut the results down to the page
      notes = notes[start:end]

  return notes
