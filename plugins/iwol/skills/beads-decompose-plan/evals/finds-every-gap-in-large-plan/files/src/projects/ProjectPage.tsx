import { useEffect, useState } from "react";
import { useNavigate, useParams } from "react-router-dom";

export function ProjectPage() {
  const { id } = useParams();
  const navigate = useNavigate();
  const [name, setName] = useState("");

  useEffect(() => {
    fetch(`/api/projects/${id}`)
      .then((response) => response.json())
      .then((body) => setName(body.project.name));
  }, [id]);

  async function remove() {
    await fetch(`/api/projects/${id}`, { method: "DELETE" });
    navigate("/projects");
  }

  return (
    <main>
      <h1>{name}</h1>
      <button onClick={remove}>Delete project</button>
    </main>
  );
}
